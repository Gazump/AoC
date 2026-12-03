// Day 3, "Foggy Forest": the survey. Which trees are real?
//
// The forest from above and to one side. The train pulls in beside it and stops, then
// surveys it in two passes. The first finds every square lined up with the map (part
// one), the second every square at an angle (part two). A tree at a corner of any
// square was planted in a pattern, and is marked in the colour of the pass that caught
// it. When both passes are done the planted trees are cut down to stumps, and the
// trees that are in no square at all are left standing: those are the real ones.
//
// Run from the repository root:
//   odin run viz/2026/day03/survey
// Keys: SPACE restart, ENTER skip to the end, P pause.
// Add `-- --record` to save the whole animation as captures/day03_survey.gif.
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

ARRIVE_SECONDS :: 6.0
PULL_BACK_START :: 6.5
PULL_BACK_END :: 10.5
PASS_SECONDS :: 14.0
PASS_ONE_START :: 11.0
PASS_TWO_START :: PASS_ONE_START + PASS_SECONDS + 2
VERDICT_START :: PASS_TWO_START + PASS_SECONDS + 2
FINISH :: VERDICT_START + 4
NEVER :: 1e9

// The view: one map cell is a diamond this many pixels across and down, and one cell
// of height is RISE pixels, before zooming.
HALF_WIDTH :: 4
HALF_HEIGHT :: 2
RISE :: 4
SCREEN_CENTRE :: rl.Vector2{640, 352}
CLOSE_ZOOM :: 3.2

TRAIN_LENGTH :: 34
TRACK_GAP :: 6 // cells between the forest's near edge and the middle of the track

GROUND :: rl.Color{6, 14, 24, 255}
UNKNOWN :: rl.Color{120, 142, 152, 255}
REAL :: rl.Color{90, 255, 140, 255}
FOG :: rl.Color{150, 175, 190, 255}
ENGINE :: rl.Color{175, 45, 55, 255}
CARRIAGE :: rl.Color{38, 84, 100, 255}
WINDOW :: rl.Color{255, 214, 120, 255}
RAIL :: rl.Color{70, 92, 108, 255}

Tree :: struct {
	cell:      rl.Vector2,
	exposed:   f64, // when the survey finds it at a corner of a square, or NEVER
	by_tilted: bool, // only squares at an angle give it away
}

Found :: struct {
	square: forest.Square,
	at:     f64,
}

Scene :: struct {
	forest:          forest.Forest,
	trees:           []Tree, // farthest from the viewer first
	found:           []Found, // in the order the survey finds them
	planted_aligned: int,
	planted_tilted:  int,
	real:            int,
}

View :: struct {
	focus: rl.Vector2, // the point, before zooming, that sits at SCREEN_CENTRE
	zoom:  f32,
}

// The whole rule for telling the trees apart: a tree at a corner of any square was
// planted. `exposed` is when the first such square is found.
is_real :: proc(tree: Tree) -> bool {
	return tree.exposed >= NEVER
}

// The survey line starts at the edge by the train and moves away from it.
line_position :: proc(woods: forest.Forest, t, pass_start: f64) -> f32 {
	progress := f32((t - pass_start) / PASS_SECONDS)
	return f32(woods.height) + 1 - (f32(woods.height) + 2) * progress
}

// When the line of a pass reaches a given row.
time_at_row :: proc(woods: forest.Forest, row: f32, pass_start: f64) -> f64 {
	progress := (f32(woods.height) + 1 - row) / (f32(woods.height) + 2)
	return pass_start + f64(progress) * PASS_SECONDS
}

build_scene :: proc(text: string) -> Scene {
	scene: Scene
	scene.forest = forest.parse(text)
	woods := scene.forest

	// A square is found once the line has passed all four corners.
	exposed := make([]f64, woods.width * woods.height)
	slice.fill(exposed, NEVER)
	scene.found = make([]Found, len(woods.squares))
	for square, i in woods.squares {
		far_row := square.corners[0].y
		for corner in square.corners {
			far_row = min(far_row, corner.y)
		}
		at := time_at_row(woods, far_row, PASS_TWO_START if square.tilted else PASS_ONE_START)
		scene.found[i] = Found{square, at}
		for corner in square.corners {
			index := int(corner.y) * woods.width + int(corner.x)
			exposed[index] = min(exposed[index], at)
		}
	}
	slice.sort_by(scene.found, proc(a, b: Found) -> bool {
		return a.at < b.at
	})

	scene.trees = make([]Tree, len(woods.trees))
	for cell, i in woods.trees {
		at := exposed[int(cell.y) * woods.width + int(cell.x)]
		tree := Tree{cell, at, at < NEVER && at >= PASS_TWO_START}
		scene.trees[i] = tree
		switch {
		case is_real(tree):
			scene.real += 1
		case tree.by_tilted:
			scene.planted_tilted += 1
		case:
			scene.planted_aligned += 1
		}
	}
	slice.sort_by(scene.trees, proc(a, b: Tree) -> bool {
		return a.cell.x + a.cell.y < b.cell.x + b.cell.y
	})
	return scene
}

flat :: proc(cell: rl.Vector2, height: f32) -> rl.Vector2 {
	return {(cell.x - cell.y) * HALF_WIDTH, (cell.x + cell.y) * HALF_HEIGHT - height * RISE}
}

project :: proc(view: View, cell: rl.Vector2, height: f32 = 0) -> rl.Vector2 {
	return SCREEN_CENTRE + (flat(cell, height) - view.focus) * view.zoom
}

// The middle of a map cell, where its tree stands.
middle :: proc(view: View, cell: rl.Vector2, height: f32 = 0) -> rl.Vector2 {
	return project(view, cell + {0.5, 0.5}, height)
}

quad :: proc(a, b, c, d: rl.Vector2, colour: rl.Color) {
	rl.DrawTriangle(a, b, c, colour)
	rl.DrawTriangle(a, c, d, colour)
}

// A box standing on the ground plane, showing its top and the two sides facing us.
draw_box :: proc(view: View, from: rl.Vector2, floor: f32, size: rl.Vector3, colour: rl.Color) {
	to := from + {size.x, size.y}
	top := floor + size.z
	quad(
		project(view, {from.x, to.y}, floor),
		project(view, to, floor),
		project(view, to, top),
		project(view, {from.x, to.y}, top),
		common.shade(colour, 0.7),
	)
	quad(
		project(view, {to.x, from.y}, floor),
		project(view, to, floor),
		project(view, to, top),
		project(view, {to.x, from.y}, top),
		common.shade(colour, 0.45),
	)
	quad(
		project(view, from, top),
		project(view, {to.x, from.y}, top),
		project(view, to, top),
		project(view, {from.x, to.y}, top),
		colour,
	)
}

// Where the front of the engine is along the track. It brakes all the way in.
train_head :: proc(woods: forest.Forest, t: f64) -> f32 {
	stop := f32(woods.width) / 2 + TRAIN_LENGTH / 2
	coming := 1 - clamp(f32(t / ARRIVE_SECONDS), 0, 1)
	return stop - 150 * coming * coming
}

draw_track :: proc(view: View, woods: forest.Forest) {
	near := f32(woods.height) + TRACK_GAP
	thick := max(view.zoom * 0.35, 1)
	for x: f32 = -90; x <= f32(woods.width) + 90; x += 2 {
		rl.DrawLineEx(project(view, {x, near - 1.1}), project(view, {x, near + 1.1}), thick, common.shade(RAIL, 0.5))
	}
	for side in ([2]f32{-0.8, 0.8}) {
		rl.DrawLineEx(
			project(view, {-90, near + side}),
			project(view, {f32(woods.width) + 90, near + side}),
			thick,
			RAIL,
		)
	}
}

draw_train :: proc(view: View, woods: forest.Forest, t: f64) {
	head := train_head(woods, t)
	side := f32(woods.height) + TRACK_GAP - 1

	// Carriages, farthest first, each with a row of lit windows.
	for carriage := 3; carriage >= 0; carriage -= 1 {
		back := head - 7.8 - f32(carriage + 1) * 6.8 + 0.8
		draw_box(view, {back, side}, 0, {6, 2, 0.4}, common.shade(CARRIAGE, 0.3))
		draw_box(view, {back, side}, 0.4, {6, 2, 1.9}, CARRIAGE)
		for window in 0 ..< 4 {
			x := back + 0.6 + f32(window) * 1.3
			quad(
				project(view, {x, side + 2}, 1.2),
				project(view, {x + 0.8, side + 2}, 1.2),
				project(view, {x + 0.8, side + 2}, 1.9),
				project(view, {x, side + 2}, 1.9),
				WINDOW,
			)
		}
	}

	// The engine: cab at the back, boiler, chimney.
	back := head - 7
	draw_box(view, {back, side}, 0, {7, 2, 0.4}, common.shade(ENGINE, 0.3))
	draw_box(view, {back, side}, 0.4, {2.5, 2, 2.4}, ENGINE)
	draw_box(view, {back + 2.5, side + 0.2}, 0.4, {4.5, 1.6, 1.5}, common.shade(ENGINE, 0.8))
	draw_box(view, {head - 1.6, side + 0.7}, 1.9, {0.6, 0.6, 1.1}, common.shade(ENGINE, 0.5))

	rl.BeginBlendMode(.ADDITIVE)
	forest.neon_dot(project(view, {head, side + 1}, 1.2), 1.1 * view.zoom, WINDOW, 1)
	rl.EndBlendMode()

	// Smoke: a puff every so often, left behind where the chimney was.
	GAP :: 0.22
	LIFE :: 3.5
	for puff := max(int((t - LIFE) / GAP), 0); f64(puff) * GAP <= t; puff += 1 {
		born := f64(puff) * GAP
		age := f32(t - born)
		at := rl.Vector2{train_head(woods, born) - 1.3 - age * 0.8, side + 1}
		radius := (0.5 + age * 0.55) * HALF_WIDTH * view.zoom
		rl.DrawCircleV(project(view, at, 3.2 + age * 2.4), radius, rl.Fade(FOG, 0.3 * (1 - age / LIFE)))
	}
}

draw_tree :: proc(view: View, tree: Tree, t: f64, verdict: f32, seed: int) {
	foot := middle(view, tree.cell)
	if foot.x < -40 || foot.x > common.WINDOW_WIDTH + 40 || foot.y < -20 || foot.y > common.WINDOW_HEIGHT + 120 {
		return
	}
	height := 1.9 + 0.7 * common.hash01(seed)
	half := 0.6 * HALF_WIDTH * view.zoom
	colour := UNKNOWN

	if is_real(tree) {
		// Left standing: it grows and turns green.
		height *= 1 + 1.5 * verdict
		half *= 1 + 0.9 * verdict
		colour = common.mix(UNKNOWN, REAL, verdict)
	} else if age := f32(t - tree.exposed); age >= 0 {
		// Caught: it takes the colour of its pass, then is cut down to a stump.
		team := forest.ORANGE if tree.by_tilted else forest.CYAN
		colour = common.mix(UNKNOWN, team, common.smoothstep(0, 0.3, age))
		colour = common.mix(colour, rl.WHITE, 0.8 * math.exp(-age * 4))
		colour = common.shade(colour, 1 - 0.45 * verdict)
		height *= 1 - 0.72 * verdict
		half *= 1 - 0.35 * verdict
	}

	skirt := middle(view, tree.cell, height * 0.2)
	tip := middle(view, tree.cell, height)
	rl.DrawLineEx(foot, skirt, max(view.zoom * 0.6, 1), common.shade(colour, 0.4))
	rl.DrawTriangle(tip, skirt - {half, 0}, skirt, colour)
	rl.DrawTriangle(tip, skirt, skirt + {half, 0}, common.shade(colour, 0.65))
	if is_real(tree) && verdict > 0 {
		// A real tree is not a neat cone.
		crown := middle(view, tree.cell, height * 0.62)
		rl.DrawCircleV(crown, half * 0.95, rl.Fade(REAL, verdict))
		rl.DrawCircleV(crown + {-half * 0.3, -half * 0.3}, half * 0.45, rl.Fade(rl.WHITE, 0.35 * verdict))
	}
}

draw_scene :: proc(scene: Scene, t: f64) {
	rl.ClearBackground(forest.VOID)
	woods := scene.forest
	width, depth := f32(woods.width), f32(woods.height)
	verdict := common.smoothstep(0, 2.5, f32(t - VERDICT_START))

	// Close on the train as it arrives, then back to take in the whole forest.
	pull := common.smoothstep(PULL_BACK_START, PULL_BACK_END, f32(t))
	close := flat({width / 2 + 6, depth - 4}, 0)
	wide := flat({width / 2, depth / 2}, 0)
	view := View{close + (wide - close) * pull, CLOSE_ZOOM + (1 - CLOSE_ZOOM) * pull}

	rlgl.DisableBackfaceCulling()
	defer rlgl.EnableBackfaceCulling()

	// The ground.
	quad(project(view, {0, 0}), project(view, {width, 0}), project(view, {width, depth}), project(view, {0, depth}), GROUND)
	for line: f32 = 0; line <= width; line += 10 {
		rl.DrawLineV(project(view, {line, 0}), project(view, {line, depth}), rl.Fade(forest.GRIDLINE, 0.5))
	}
	for line: f32 = 0; line <= depth; line += 10 {
		rl.DrawLineV(project(view, {0, line}), project(view, {width, line}), rl.Fade(forest.GRIDLINE, 0.5))
	}

	// Squares the survey has found: a flash on the ground, then a faint trace.
	rl.BeginBlendMode(.ADDITIVE)
	squares_found := 0
	for found in scene.found {
		age := f32(t - found.at)
		if age < 0 {
			break // found squares are in time order
		}
		squares_found += 1
		strength := 0.07 * (1 - 0.7 * verdict) + math.exp(-age * 3)
		colour := forest.colour_of(found.square)
		for i in 0 ..< 4 {
			from := middle(view, found.square.corners[i])
			to := middle(view, found.square.corners[(i + 1) % 4])
			if strength > 0.25 {
				forest.neon_line(from, to, colour, strength)
			} else {
				rl.DrawLineV(from, to, rl.Fade(colour, strength))
			}
		}
	}

	// The survey line of whichever pass is running, lit from the train.
	lamp := project(view, {width / 2, depth + TRACK_GAP}, 2.4)
	passes := [2]f64{PASS_ONE_START, PASS_TWO_START}
	for start, pass in passes {
		if t < start || t > start + PASS_SECONDS {
			continue
		}
		row := line_position(woods, t, start)
		colour := forest.ORANGE if pass == 1 else forest.CYAN
		left, right := project(view, {0, row}), project(view, {width, row})
		rl.DrawTriangle(lamp, left, right, rl.Fade(colour, 0.05))
		forest.neon_line(left, right, colour, 1.3)
	}
	rl.EndBlendMode()

	// Trees, farthest first so nearer ones stand in front.
	unexposed, caught_aligned, caught_tilted := 0, 0, 0
	for tree, i in scene.trees {
		switch {
		case t < tree.exposed:
			unexposed += 1
		case tree.by_tilted:
			caught_tilted += 1
		case:
			caught_aligned += 1
		}
		draw_tree(view, tree, t, verdict, i)
	}

	// Each real tree gets a beacon, so it can be picked out from a distance.
	if verdict > 0 {
		rl.BeginBlendMode(.ADDITIVE)
		for tree, i in scene.trees {
			if !is_real(tree) {
				continue
			}
			foot := middle(view, tree.cell)
			top := middle(view, tree.cell, 4 + 16 * verdict)
			rl.DrawRectangleGradientV(i32(foot.x) - 1, i32(top.y), 3, i32(foot.y - top.y), rl.Fade(REAL, 0), rl.Fade(REAL, 0.75 * verdict))
			ripple := math.mod(f32(t) * 0.5 + common.hash01(i), 1)
			reach := (1.5 + 5 * ripple) * math.SQRT_TWO * view.zoom
			rl.DrawEllipseLines(i32(foot.x), i32(foot.y), reach * HALF_WIDTH, reach * HALF_HEIGHT, rl.Fade(REAL, verdict * (1 - ripple)))
			rl.DrawEllipseLines(i32(foot.x), i32(foot.y), 2.2 * HALF_WIDTH * view.zoom, 2.2 * HALF_HEIGHT * view.zoom, rl.Fade(REAL, 0.8 * verdict))
		}
		rl.EndBlendMode()
	}

	// Fog lying over the forest. The first pass clears it as it goes.
	for puff in 0 ..< 90 {
		cell := rl.Vector2{common.hash01(puff * 3) * width, common.hash01(puff * 3 + 1) * depth}
		cleared := common.smoothstep(0, 2.5, f32(t - time_at_row(woods, cell.y, PASS_ONE_START)))
		if cleared >= 1 {
			continue
		}
		cell.x += 3 * math.sin(f32(t) * 0.25 + f32(puff))
		at := project(view, cell, 1.5)
		radius := (9 + 10 * common.hash01(puff * 3 + 2)) * HALF_WIDTH * view.zoom
		rlgl.PushMatrix()
		rlgl.Translatef(at.x, at.y, 0)
		rlgl.Scalef(1, 0.5, 1)
		rl.DrawCircleGradient({0, 0}, radius, rl.Fade(FOG, 0.2 * (1 - cleared)), rl.Fade(FOG, 0))
		rlgl.PopMatrix()
	}

	draw_track(view, woods)
	draw_train(view, woods, t)

	// Readouts. While the view is close, trees run under the text, so darken behind it.
	if pull < 1 {
		rl.DrawRectangleGradientV(0, 0, common.WINDOW_WIDTH, 170, rl.Fade(forest.VOID, 0.85 * (1 - pull)), rl.Fade(forest.VOID, 0))
		rl.DrawRectangleGradientV(0, 570, common.WINDOW_WIDTH, 150, rl.Fade(forest.VOID, 0), rl.Fade(forest.VOID, 0.85 * (1 - pull)))
	}
	rl.DrawText(forest.TITLE, 30, 22, 30, forest.PALE)
	rl.DrawText("THE SURVEY  //  WHICH TREES ARE REAL?", 30, 60, 18, forest.FAINT)
	status: cstring
	status_colour := forest.PALE
	switch {
	case t < ARRIVE_SECONDS:
		status = "THE TRAIN PULLS IN BESIDE THE FOREST"
	case t < PASS_ONE_START:
		status = "NATURAL FOREST, OR A PLANTATION?"
	case t < PASS_ONE_START + PASS_SECONDS:
		status, status_colour = "FIRST PASS: SQUARES LINED UP WITH THE MAP", forest.CYAN
	case t < PASS_TWO_START:
		status = "FIRST PASS DONE"
	case t < PASS_TWO_START + PASS_SECONDS:
		status, status_colour = "SECOND PASS: SQUARES AT AN ANGLE", forest.ORANGE
	case t < VERDICT_START:
		status = "SECOND PASS DONE"
	case:
		status, status_colour = "PLANTED TREES CUT TO STUMPS. THE REST ARE REAL.", REAL
	}
	rl.DrawText(status, 30, 92, 18, status_colour)

	right: i32 = common.WINDOW_WIDTH - 30
	heading: cstring = "REAL TREES" if verdict > 0.5 else "TREES IN NO SQUARE SO FAR"
	common.draw_text_right(heading, right, 22, 18, forest.FAINT)
	common.draw_text_right(fmt.ctprintf("%04d", unexposed), right, 44, 72, common.mix(forest.PALE, REAL, verdict))
	common.draw_text_right(fmt.ctprintf("OF %d TREES", len(scene.trees)), right, 118, 20, forest.FAINT)

	forest.draw_meter(30, 612, 300, "PLANTED: LINED UP", caught_aligned, scene.planted_aligned, forest.CYAN)
	forest.draw_meter(30, 662, 300, "PLANTED: AT AN ANGLE", caught_tilted, scene.planted_tilted, forest.ORANGE)

	common.draw_text_right(fmt.ctprintf("SQUARES FOUND  %d", squares_found), right, 640, 20, forest.PALE)
	common.draw_text_right("a tree at a corner of any square was planted; a tree in no square is real", right, 668, 16, forest.FAINT)
}

main :: proc() {
	common.open_window("Advent of Code 2026, Day 3: the survey")
	defer rl.CloseWindow()

	text, ok := common.read_input(YEAR, DAY)
	if !ok {
		common.show_missing_input(YEAR, DAY)
		return
	}
	scene := build_scene(text)
	moments := [?]f64{2.5, 5.9, 9, 18, 34, VERDICT_START + 1, FINISH + 3}
	common.run("day03_survey", FINISH, moments[:], scene, draw_scene)
}
