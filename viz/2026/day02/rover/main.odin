// Day 2, "Fulminating Farmland": the rover.
//
// A side view of the farm under a storm. The program is a block of coloured chips at
// the top; reordering sends every chip flying to its new place. Then the robot drives
// along the line of waypoint posts doing each chip's job, and what it leaves behind
// stays in the field. The camera pulls back as the robot speeds up.
//
// Run from the repository root:
//   odin run viz/2026/day02/rover
// Keys: SPACE restart, ENTER skip to the end, P pause.
// Add `-- --record` to save the whole animation as captures/day02_rover.gif.
package main

import "core:fmt"
import "core:math"
import rl "vendor:raylib"
import "vendor:raylib/rlgl"

import "../../../common"
import "../farm"

YEAR :: 2026
DAY :: 2

SORT_BEGIN :: 1.5
SORT_FINISH :: 8.5
RUN_START :: 10.0
FASTEST_GAP :: 0.04

// The program block.
CHIP_COLUMNS :: 96
CHIP_WIDTH :: 12
CHIP_HEIGHT :: 10
TAPE_X :: (common.WINDOW_WIDTH - CHIP_COLUMNS * CHIP_WIDTH) / 2
TAPE_Y :: 62

// The farm scene, in window pixels.
SCENE_TOP :: 190
GROUND_Y :: 560
SCENE_BOTTOM :: 660
ROBOT_SCREEN_X :: 440

// World units: the ground is y = 0 and up is negative.
SPACING :: 70 // distance between waypoints
REACH :: 44 // the robot parks this far short so its arm is over the waypoint
LAMP_Y :: -40

SKY_TOP :: rl.Color{12, 14, 38, 255}
SKY_LOW :: rl.Color{58, 44, 78, 255}
SOIL :: rl.Color{62, 43, 32, 255}
STEEL :: rl.Color{202, 208, 220, 255}
DARK_STEEL :: rl.Color{70, 74, 90, 255}

chip_position :: proc(place: int) -> rl.Vector2 {
	return {f32(TAPE_X + (place % CHIP_COLUMNS) * CHIP_WIDTH), f32(TAPE_Y + (place / CHIP_COLUMNS) * CHIP_HEIGHT)}
}

// A spray of particles from a point, `since` seconds after it started.
draw_burst :: proc(origin: rl.Vector2, seed: int, since: f32, paint: rl.Color) {
	LIFE :: 0.7
	if since < 0 || since > LIFE {
		return
	}
	for k in 0 ..< 9 {
		angle := -math.PI * (0.15 + 0.7 * common.hash01(seed * 13 + k))
		speed := 60 + 110 * common.hash01(seed * 17 + k)
		position := origin + rl.Vector2{math.cos(angle), math.sin(angle)} * speed * since
		position.y += 260 * since * since // gravity
		rl.DrawCircleV(position, 3.5, rl.Fade(paint, 1 - since / LIFE))
	}
}

// What a job leaves behind at a waypoint, `since` seconds after the robot arrived.
// Drawn around x = 0; the caller moves and scales it into place.
draw_result :: proc(colour, waypoint: int, since: f32, t: f64) {
	x: f32 = 0
	paint := farm.PALETTE[colour]
	grow := common.smoothstep(0, 0.35, since)

	switch colour {
	case 0:
		// Weed: pulled up and left wilting.
		for k in 0 ..< 4 {
			lean := (f32(k) - 1.5) * 9
			rl.DrawLineEx({x, 0}, {x + lean * grow, -16 * grow}, 3, common.shade(paint, 0.8))
		}
	case 1:
		// Fertilize: a mound of feed.
		rl.DrawEllipse(i32(x), -5, 18 * grow, 11 * grow, paint)
		rl.DrawEllipse(i32(x) - 4, -8, 7 * grow, 4 * grow, common.mix(paint, rl.WHITE, 0.35))
	case 2:
		// Catch thunder: the lamp is charged and keeps glowing.
		pulse := 0.75 + 0.25 * f32(math.sin(t * 5 + f64(waypoint)))
		rl.DrawCircleV({x, LAMP_Y}, 26 * grow, rl.Fade(paint, 0.22 * pulse))
		rl.DrawCircleV({x, LAMP_Y}, 13 * grow, paint)
		if since < 0.16 {
			farm.draw_bolt({x + 60, -520}, {x, LAMP_Y}, waypoint, 5, rl.WHITE)
		}
	case 3:
		// Plant: a seedling that keeps growing after the robot has gone.
		height := 12 + 40 * common.smoothstep(0, 1.6, since)
		rl.DrawLineEx({x, 0}, {x, -height}, 4, common.shade(paint, 0.7))
		rl.DrawEllipse(i32(x) - 9, i32(-height), 10, 5, paint)
		rl.DrawEllipse(i32(x) + 9, i32(-height * 0.7), 10, 5, paint)
	case 4:
		// Water: a puddle.
		rl.DrawEllipse(i32(x), 4, 24 * grow, 6 * grow, paint)
		rl.DrawEllipse(i32(x) - 6, 3, 8 * grow, 2 * grow, common.mix(paint, rl.WHITE, 0.5))
	case 5:
		// Harvest: a full crate.
		rl.DrawRectangleV({x - 15, -22 * grow}, {30, 22 * grow}, common.shade(paint, 0.55))
		rl.DrawRectangleV({x - 15, -22 * grow}, {30, 5 * grow}, paint)
		for k in 0 ..< 3 {
			rl.DrawCircleV({x - 9 + f32(k) * 9, -24 * grow}, 5 * grow, paint)
		}
	}
	draw_burst({x, -10}, waypoint, since, paint)
}

draw_robot :: proc(x: f32, moment: farm.Moment, eye: rl.Color, t: f64) {
	moving := moment.step >= 0 && moment.job == 0
	bob := f32(math.sin(t * 22)) * 1.5 if moving else 0

	// Arm: swings down over the waypoint while the job is done.
	swing := f32(math.sin(f64(moment.job) * math.PI))
	shoulder := rl.Vector2{x + 24, -40 + bob}
	hand := rl.Vector2{x + REACH, -30 + 22 * swing}
	rl.DrawLineEx(shoulder, hand, 6, DARK_STEEL)
	rl.DrawCircleV(hand, 6, eye)

	// Lightning rod.
	rl.DrawLineEx({x - 8, -52 + bob}, {x - 16, -88 + bob}, 3, DARK_STEEL)
	rl.DrawCircleV({x - 16, -88 + bob}, 4, farm.PALETTE[2])

	// Body, head and eye.
	rl.DrawRectangleRounded({x - 32, -54 + bob, 62, 34}, 0.45, 8, STEEL)
	rl.DrawRectangleRec({x - 32, -34 + bob, 62, 6}, eye)
	rl.DrawCircleV({x + 10, -62 + bob}, 15, STEEL)
	rl.DrawCircleV({x + 16, -64 + bob}, 7, rl.BLACK)
	rl.DrawCircleV({x + 16, -64 + bob}, 5, eye)

	// Wheels, with a spoke so they are seen to turn.
	for side in 0 ..< 2 {
		hub := rl.Vector2{x - 20 + f32(side) * 38, -13}
		turn := x / 13
		spoke := rl.Vector2{math.cos(turn), math.sin(turn)} * 10
		rl.DrawCircleV(hub, 13, rl.BLACK)
		rl.DrawCircleV(hub, 9, DARK_STEEL)
		rl.DrawLineEx(hub - spoke, hub + spoke, 3, STEEL)
	}
}

draw_scene :: proc(scene: farm.Farm, t: f64) {
	rl.ClearBackground(common.BACKGROUND)
	count := len(scene.original)
	moment := farm.moment_at(scene, t)
	running := moment.step >= 0 && moment.step < count
	current := scene.steps[clamp(moment.step, 0, count - 1)]

	rl.DrawText(farm.TITLE, TAPE_X, 18, 28, common.TEXT)
	caption: cstring = "the program as written"
	if t >= SORT_BEGIN && t < SORT_FINISH {
		caption = "reordering: r first, then v, b, g, y, o"
	} else if t >= SORT_FINISH {
		caption = "the reordered program"
	}
	common.draw_text_right(caption, TAPE_X + CHIP_COLUMNS * CHIP_WIDTH, 26, 18, common.DIM)

	// --- The farm ---------------------------------------------------------------
	// Smooth the step length so the camera does not lurch from one step to the next.
	gap := moment.gap
	if running && moment.step + 1 < count {
		this_gap := scene.starts[moment.step + 1] - scene.starts[moment.step]
		next_gap := scene.starts[moment.step + 2] - scene.starts[moment.step + 1]
		through := (t - scene.starts[moment.step]) / this_gap
		gap = f32(this_gap + (next_gap - this_gap) * through)
	}
	zoom := 0.42 + 0.58 * common.smoothstep(0.05, 0.7, gap)
	// When the camera pulls back, the robot and its handiwork are drawn larger than
	// life so they can still be read.
	detail := math.pow(1 / zoom, 0.6)
	robot_x := moment.position * SPACING - REACH

	rl.BeginScissorMode(0, SCENE_TOP, common.WINDOW_WIDTH, SCENE_BOTTOM - SCENE_TOP)
	rl.DrawRectangleGradientV(0, SCENE_TOP, common.WINDOW_WIDTH, GROUND_Y - SCENE_TOP, SKY_TOP, SKY_LOW)

	// Thunder lights the sky, but only while the robot is slow enough for it not to strobe.
	if running && current.colour == 2 && moment.job > 0 && gap > 0.25 {
		rl.DrawRectangle(0, SCENE_TOP, common.WINDOW_WIDTH, GROUND_Y - SCENE_TOP, rl.Fade(rl.WHITE, 0.16 * (1 - moment.job)))
	}

	// Storm clouds and hills drift past more slowly than the ground.
	for k in 0 ..< 9 {
		drift := f32(k) * 190 - robot_x * 0.04 * zoom + f32(t) * 6
		x := math.mod(math.mod(drift, 1600) + 1600, 1600) - 160
		y := f32(SCENE_TOP + 40) + 50 * common.hash01(k * 5)
		rl.DrawEllipse(i32(x), i32(y), 150, 34, rl.Color{30, 30, 56, 255})
		rl.DrawEllipse(i32(x) + 70, i32(y) + 14, 110, 26, rl.Color{24, 24, 48, 255})
	}
	for layer in 0 ..< 2 {
		depth := 0.10 + 0.12 * f32(layer)
		shade := rl.Color{34, 30, 58, 255} if layer == 0 else rl.Color{40, 34, 52, 255}
		for x := i32(0); x < common.WINDOW_WIDTH; x += 6 {
			along := (f32(x) + robot_x * depth * zoom) * (0.006 + 0.004 * f32(layer))
			height := i32(48 - 20 * f32(layer) + 26 * math.sin(along) + 12 * math.sin(along * 2.7))
			rl.DrawRectangle(x, GROUND_Y - height, 6, height, shade)
		}
	}
	// Now and then the storm throws a fork of its own, far off behind the hills.
	STORM_PERIOD :: 2.6
	strike := int(t / STORM_PERIOD)
	into := f32(t - f64(strike) * STORM_PERIOD)
	if into < 0.2 && common.hash01(strike * 3) > 0.35 {
		x := 80 + 1120 * common.hash01(strike * 3 + 1)
		lean := 160 * (common.hash01(strike * 3 + 2) - 0.5)
		glow := 1 - into / 0.2
		rl.DrawRectangle(0, SCENE_TOP, common.WINDOW_WIDTH, GROUND_Y - SCENE_TOP, rl.Fade(rl.WHITE, 0.05 * glow))
		farm.draw_bolt({x, SCENE_TOP + 90}, {x + lean, GROUND_Y - 50}, strike, 2, rl.Fade(farm.PALETTE[2], 0.7 * glow))
	}

	rl.DrawRectangle(0, GROUND_Y, common.WINDOW_WIDTH, SCENE_BOTTOM - GROUND_Y, SOIL)

	// Rain, slanting with the wind.
	for drop in 0 ..< 110 {
		fall := f32(t) * (520 + 260 * common.hash01(drop * 3)) + 700 * common.hash01(drop * 3 + 1)
		y := SCENE_TOP + math.mod(fall, GROUND_Y - SCENE_TOP)
		x := math.mod(common.hash01(drop * 3 + 2) * common.WINDOW_WIDTH + 2000 - (y - SCENE_TOP) * 0.25, common.WINDOW_WIDTH)
		rl.DrawLineEx({x, y}, {x - 4, y + 16}, 1, rl.Fade(farm.PALETTE[4], 0.22))
	}

	camera := rl.Camera2D {
		offset = {ROBOT_SCREEN_X, GROUND_Y},
		target = {robot_x, 0},
		zoom   = zoom,
	}
	rl.BeginMode2D(camera)

	// Time since the robot arrived at each waypoint it has stopped at.
	visited := make([]f32, scene.total + 1, context.temp_allocator)
	for step, i in scene.steps {
		if i > moment.step {
			break
		}
		since := f32(t - farm.arrival(scene, i))
		if since >= 0 {
			visited[step.to] = max(since, 0.0001)
		}
	}

	first := max(int((robot_x - ROBOT_SCREEN_X / zoom) / SPACING) - 1, 0)
	last := min(int((robot_x + (common.WINDOW_WIDTH - ROBOT_SCREEN_X) / zoom) / SPACING) + 1, scene.total)
	for waypoint in first ..= last {
		x := f32(waypoint * SPACING)
		paint := farm.PALETTE[waypoint % farm.COLOURS]
		rl.DrawEllipse(i32(x), 3, 26, 6, common.shade(SOIL, 0.7))
		rl.DrawRectangleV({x - 2, LAMP_Y}, {4, -LAMP_Y}, DARK_STEEL)
		rl.DrawCircleV({x, LAMP_Y}, 8, common.shade(paint, 0.55))
		if visited[waypoint] > 0 {
			rlgl.PushMatrix()
			rlgl.Translatef(x, 0, 0)
			rlgl.Scalef(detail, detail, 1)
			draw_result(waypoint % farm.COLOURS, waypoint, visited[waypoint], t)
			rlgl.PopMatrix()
		}
	}
	// Ring the waypoint the robot is heading for.
	if running {
		rl.DrawRing({f32(current.to * SPACING), LAMP_Y}, 12, 15, 0, 360, 24, rl.WHITE)
	}

	rl.EndMode2D()

	// The robot has its own camera so it can be enlarged without moving.
	camera.zoom = zoom * detail
	rl.BeginMode2D(camera)
	eye := farm.PALETTE[current.colour] if running else common.DIM
	draw_robot(robot_x, moment, eye, t)
	rl.EndMode2D()
	rl.EndScissorMode()

	// --- The program block --------------------------------------------------------
	for colour, i in scene.original {
		target := scene.destination[i]
		flight := farm.stagger(target, count, t, SORT_BEGIN, SORT_FINISH, 1.8)
		from, to := chip_position(i), chip_position(target)
		position := from + (to - from) * flight
		// Chips hop out of the block while they fly, each to its own height.
		position.y -= math.sin(flight * math.PI) * (10 + 40 * common.hash01(i))
		paint := farm.PALETTE[colour]
		if moment.step > target {
			paint = common.shade(paint, 0.28) // already carried out
		}
		rl.DrawRectangleV(position, {CHIP_WIDTH - 2, CHIP_HEIGHT - 2}, paint)
	}
	if running {
		cursor := chip_position(moment.step)
		rl.DrawRectangleLinesEx({cursor.x - 3, cursor.y - 3, CHIP_WIDTH + 4, CHIP_HEIGHT + 4}, 2, rl.WHITE)
	}

	// --- Readouts -----------------------------------------------------------------
	if running {
		rl.DrawText(fmt.ctprintf("step %d of %d", moment.step + 1, count), 40, SCENE_TOP + 14, 18, common.TEXT)
		job := fmt.ctprintf("%c  %s  +%d", rune(farm.LETTERS[current.colour]), farm.ACTIONS[current.colour], current.distance)
		rl.DrawText(job, 40, SCENE_TOP + 38, 34, farm.PALETTE[current.colour])
	} else if moment.step >= count {
		rl.DrawText("program complete", 40, SCENE_TOP + 14, 18, common.TEXT)
		rl.DrawText(fmt.ctprintf("total distance %d", scene.total), 40, SCENE_TOP + 38, 34, common.GOLD)
	} else {
		rl.DrawText("waiting for the reordered program", 40, SCENE_TOP + 14, 18, common.TEXT)
	}
	common.draw_text_right(fmt.ctprintf("distance  %d", int(moment.position)), common.WINDOW_WIDTH - 40, SCENE_TOP + 14, 30, common.TEXT)
	farm.draw_legend(scene, farm.jobs_done(scene, moment), common.WINDOW_HEIGHT - 44)
}

main :: proc() {
	common.open_window("Advent of Code 2026, Day 2: the rover")
	defer rl.CloseWindow()

	text, ok := common.read_input(YEAR, DAY)
	scene: farm.Farm
	if ok {
		scene = farm.build(text, RUN_START, FASTEST_GAP)
		ok = len(scene.steps) > 0
	}
	finish := farm.end_time(scene) if ok else 0

	if ok && common.record_requested() {
		common.record_gif("day02_rover", finish + 5, scene, draw_scene)
		return
	}
	if ok && common.shots_requested() {
		moments := [?]f64{0.5, 5, 10.8, 12.9, 30, finish - 1.3, finish + 3}
		for moment, i in moments {
			// Present the same frame a few times so the saved buffer is this one.
			for _ in 0 ..< 3 {
				rl.BeginDrawing()
				draw_scene(scene, moment)
				rl.EndDrawing()
				free_all(context.temp_allocator)
			}
			common.save_shot(fmt.tprintf("day02_rover_%d", i + 1))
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
			rl.DrawText("SPACE restart   ENTER skip to end   P pause", 40, common.WINDOW_HEIGHT - 16, 10, common.DIM)
		} else {
			rl.ClearBackground(common.BACKGROUND)
			rl.DrawText(fmt.ctprintf("Missing input: %s", common.input_path(YEAR, DAY)), 40, 40, 24, common.GOLD)
			rl.DrawText("Run from the repository root.", 40, 76, 20, common.DIM)
		}
		rl.EndDrawing()
		free_all(context.temp_allocator)
	}
}
