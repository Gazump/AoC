// Day 2, "Fulminating Farmland": puzzle logic and timing shared by its visualizations.
//
// Waypoints lie along one line, coloured r o y g b v over and over. The robot starts on
// a red waypoint; each letter of its program sends it forward to the next waypoint of
// that colour. Part two reorders the program first. Here each colour is also a job the
// robot does when it arrives.
package farm

import "core:fmt"
import "core:math"
import rl "vendor:raylib"

import "../../../common"

COLOURS :: 6
LETTERS := [COLOURS]u8{'r', 'o', 'y', 'g', 'b', 'v'}
ACTIONS := [COLOURS]cstring{"weed", "fertilize", "catch thunder", "plant", "water", "harvest"}
PALETTE := [COLOURS]rl.Color {
	{235, 72, 72, 255},
	{245, 150, 50, 255},
	{250, 222, 72, 255},
	{92, 204, 96, 255},
	{84, 156, 248, 255},
	{176, 108, 240, 255},
}

// Part two's order: every r first, then v, b, g, y and o.
SORT_RANK := [COLOURS]int{0, 5, 4, 3, 2, 1}

TITLE :: "Day 2: Fulminating Farmland"

// One instruction carried out: where the robot went and how far that was.
Step :: struct {
	colour:   int,
	distance: int,
	from, to: int, // waypoint numbers; waypoint 0 is the red one it starts on
}

Farm :: struct {
	original:    []int, // the program as given, as colour numbers 0..5
	sorted:      []int, // the program that is run: reordered, or as written for part one
	destination: []int, // where each original instruction ends up in `sorted`
	steps:       []Step, // the reordered program, carried out
	total:       int, // total distance of the reordered program
	counts:      [COLOURS]int, // how many instructions of each colour
	starts:      []f64, // when each step begins; one extra entry for the end
}

parse :: proc(text: string) -> []int {
	program := make([dynamic]int)
	for i in 0 ..< len(text) {
		for letter, colour in LETTERS {
			if text[i] == letter {
				append(&program, colour)
			}
		}
	}
	return program[:]
}

// Carries out a program, returning each step and the total distance.
run :: proc(program: []int) -> (steps: []Step, total: int) {
	steps = make([]Step, len(program))
	position := 0
	for colour, i in program {
		distance := colour - position % COLOURS
		if distance <= 0 {
			distance += COLOURS
		}
		steps[i] = Step{colour, distance, position, position + distance}
		position += distance
	}
	return steps, position
}

FIRST_GAP :: 1.0 // seconds for the first and last steps
GAP_DECAY :: 0.88 // each step nearer the middle takes this much less time
TRAVEL :: 0.6 // share of a step spent moving; the rest is the job

// Builds everything from the puzzle input. Steps begin at `run_start` seconds, start
// and finish slowly, and take `fastest_gap` seconds each through the middle.
// With `reorder` false the program is run as written, which is part one.
build :: proc(text: string, run_start, fastest_gap: f64, reorder := true) -> Farm {
	farm: Farm
	farm.original = parse(text)
	count := len(farm.original)

	// A stable counting sort into part two's order.
	for colour in farm.original {
		farm.counts[colour] += 1
	}
	next: [COLOURS]int
	offset := 0
	for rank in 0 ..< COLOURS {
		for colour in 0 ..< COLOURS {
			if SORT_RANK[colour] == rank && reorder {
				next[colour] = offset
				offset += farm.counts[colour]
			}
		}
	}
	farm.sorted = make([]int, count)
	farm.destination = make([]int, count)
	for colour, i in farm.original {
		place := next[colour] if reorder else i
		farm.destination[i] = place
		farm.sorted[place] = colour
		next[colour] += 1
	}

	farm.steps, farm.total = run(farm.sorted)

	farm.starts = make([]f64, count + 1)
	t := run_start
	for i in 0 ..< count {
		farm.starts[i] = t
		from_an_end := f64(min(i, count - 1 - i))
		t += max(fastest_gap, FIRST_GAP * math.pow(GAP_DECAY, from_an_end))
	}
	farm.starts[count] = t
	return farm
}

end_time :: proc(farm: Farm) -> f64 {
	return farm.starts[len(farm.steps)]
}

// When a step's job begins, which is when the robot arrives.
arrival :: proc(farm: Farm, step: int) -> f64 {
	return farm.starts[step] + (farm.starts[step + 1] - farm.starts[step]) * TRAVEL
}

// What the robot is doing at a moment in time.
Moment :: struct {
	step:     int, // -1 before the run, len(steps) once it is over
	position: f32, // in waypoints, fractional while moving
	job:      f32, // 0 while moving, then 0..1 through the job
	gap:      f32, // how long the current step lasts, a measure of speed
}

moment_at :: proc(farm: Farm, t: f64) -> Moment {
	count := len(farm.steps)
	if count == 0 || t < farm.starts[0] {
		return {-1, 0, 0, FIRST_GAP}
	}
	if t >= farm.starts[count] {
		return {count, f32(farm.total), 1, FIRST_GAP}
	}

	// Binary search for the step in progress.
	low, high := 0, count - 1
	for low < high {
		middle := (low + high + 1) / 2
		if farm.starts[middle] <= t {
			low = middle
		} else {
			high = middle - 1
		}
	}

	step := farm.steps[low]
	gap := farm.starts[low + 1] - farm.starts[low]
	through := f32((t - farm.starts[low]) / gap)
	if through < TRAVEL {
		eased := common.smoothstep(0, 1, through / TRAVEL)
		return {low, f32(step.from) + f32(step.distance) * eased, 0, f32(gap)}
	}
	return {low, f32(step.to), (through - TRAVEL) / (1 - TRAVEL), f32(gap)}
}

// Progress (0..1) of one item in a staggered animation: `count` items set off one
// after another between `begin` and `finish`, each taking `travel` seconds.
stagger :: proc(index, count: int, t, begin, finish, travel: f64) -> f32 {
	setting_off := begin + (finish - begin - travel) * f64(index) / f64(max(count - 1, 1))
	return common.smoothstep(0, 1, f32((t - setting_off) / travel))
}

// A jagged bolt between two points, redrawn differently for each `seed`.
draw_bolt :: proc(from, to: rl.Vector2, seed: int, thickness: f32, colour: rl.Color) {
	SEGMENTS :: 9
	along := to - from
	across := rl.Vector2{-along.y, along.x} * 0.12
	previous := from
	for i in 1 ..= SEGMENTS {
		point := from + along * (f32(i) / SEGMENTS)
		if i < SEGMENTS {
			point += across * (common.hash01(seed * 31 + i) * 2 - 1)
		}
		rl.DrawLineEx(previous, point, thickness, colour)
		previous = point
	}
}

// The colour key along the bottom of the window, with how many of each job are done.
draw_legend :: proc(farm: Farm, done: [COLOURS]int, y: i32) {
	x: i32 = 40
	for colour in 0 ..< COLOURS {
		rl.DrawRectangle(x, y, 18, 18, PALETTE[colour])
		rl.DrawText(fmt.ctprintf("%c", rune(LETTERS[colour])), x + 5, y + 1, 16, rl.BLACK)
		// Sized for the finished count so the key does not shift as numbers grow.
		widest := fmt.ctprintf("%s %d/%d", ACTIONS[colour], farm.counts[colour], farm.counts[colour])
		label := fmt.ctprintf("%s %d/%d", ACTIONS[colour], done[colour], farm.counts[colour])
		rl.DrawText(label, x + 24, y + 1, 16, common.TEXT)
		x += 24 + rl.MeasureText(widest, 16) + 26
	}
}

// How many jobs of each colour have begun by step `current`.
jobs_done :: proc(farm: Farm, moment: Moment) -> [COLOURS]int {
	done: [COLOURS]int
	for step, i in farm.steps {
		if i > moment.step || (i == moment.step && moment.job == 0) {
			break
		}
		done[step.colour] += 1
	}
	return done
}
