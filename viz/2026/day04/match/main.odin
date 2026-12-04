// Day 4, part two, on a code small enough to follow: which stripes have to match?
//
// The code here is made up for the purpose: twenty stripes in three colours, with a
// pattern five long. Unreadable stripes are wild and drawn as "?". Lengths are tried
// from the number of colours upwards. For a length, the code is marked off into
// repeats, and one slot of the pattern at a time is checked: the stripes that would
// land in that slot lift out of the row, numbered by their place in the code. The
// first readable one is the reference. Each later one is joined to it by an arc and
// must be the same colour ("="); a wild one matches anything and is passed over. A
// slot that agrees drops its colour into the pattern underneath. One "≠" throws the
// length out. At the length that works the pattern is repeated under the whole code
// and fills in the wild stripes.
//
// Run from the repository root:
//   odin run viz/2026/day04/match
// Keys: SPACE restart, ENTER skip to the end, P pause.
// Add `-- --record` to save the whole animation as captures/day04_match.gif.
package main

import "core:fmt"
import "core:math"
import rl "vendor:raylib"

import "../../../common"
import "../barcode"

// Not puzzle input: a small code written for this visualization.
CODE :: "rggr????r?rg??br?grb"

PITCH :: 56
BAR :: 46
TAPE_TOP :: 150
TAPE_HEIGHT :: 130
LIFT :: 32
PATTERN_TOP :: 372
PATTERN_HEIGHT :: 110
COUNTER_Y :: 552
ENDING :: 9.0 // seconds the ending lasts

Kind :: enum {
	Intro, // a new length: the code is marked off into repeats
	Lift, // the stripes of one slot lift out of the row
	Wild, // an unreadable stripe: matches anything
	Reference, // the first readable stripe of the slot
	Match,
	Clash,
	Settle, // the slot agreed: its colour drops into the pattern
	Reject, // the length is thrown out
	Success,
}

Step :: struct {
	kind:   Kind,
	length: int,
	slot:   int, // -1 when no slot is being checked
	at:     int, // the stripe this step is about, or -1
	group:  int, // index of the first step of this slot
	start:  f64,
	lasts:  f64,
}

Scene :: struct {
	stripes: []u8,
	steps:   []Step,
	finish:  f64,
}

seconds :: proc(kind: Kind) -> f64 {
	switch kind {
	case .Intro:
		return 1.4
	case .Lift:
		return 0.6
	case .Wild:
		return 0.45
	case .Reference:
		return 0.6
	case .Match:
		return 0.85
	case .Clash:
		return 2.2
	case .Settle:
		return 0.6
	case .Reject:
		return 1.0
	case .Success:
		return ENDING
	}
	return 1
}

// Writes out the whole search as a list of steps, in the order they are shown.
build_scene :: proc() -> Scene {
	scene: Scene
	scene.stripes = barcode.parse(CODE)
	stripes := scene.stripes
	steps := make([dynamic]Step)
	t := 1.0
	add :: proc(steps: ^[dynamic]Step, t: ^f64, kind: Kind, length, slot, at, group: int) {
		append(steps, Step{kind, length, slot, at, group, t^, seconds(kind)})
		t^ += seconds(kind)
	}

	present: [7]bool
	for stripe in stripes {
		present[stripe] = true
	}
	first := 0
	for colour in 1 ..= 6 {
		first += 1 if present[colour] else 0
	}

	search: for length in max(first, 1) ..= len(stripes) {
		add(&steps, &t, .Intro, length, -1, -1, len(steps))
		for slot in 0 ..< length {
			group := len(steps)
			add(&steps, &t, .Lift, length, slot, -1, group)
			reference := -1
			for at := slot; at < len(stripes); at += length {
				switch {
				case stripes[at] == barcode.UNKNOWN:
					add(&steps, &t, .Wild, length, slot, at, group)
				case reference < 0:
					reference = at
					add(&steps, &t, .Reference, length, slot, at, group)
				case stripes[at] == stripes[reference]:
					add(&steps, &t, .Match, length, slot, at, group)
				case:
					add(&steps, &t, .Clash, length, slot, at, group)
					add(&steps, &t, .Reject, length, slot, at, group)
					continue search
				}
			}
			add(&steps, &t, .Settle, length, slot, -1, group)
		}
		add(&steps, &t, .Success, length, -1, -1, len(steps))
		break
	}
	scene.steps = steps[:]
	scene.finish = t
	return scene
}

// The colour a slot of the pattern takes: its first readable stripe.
slot_colour :: proc(stripes: []u8, length, slot: int) -> u8 {
	for at := slot; at < len(stripes); at += length {
		if stripes[at] != barcode.UNKNOWN {
			return stripes[at]
		}
	}
	return barcode.UNKNOWN
}

text_centred :: proc(text: cstring, centre_x, y: f32, size: i32, colour: rl.Color) {
	rl.DrawText(text, i32(centre_x) - rl.MeasureText(text, size) / 2, i32(y), size, colour)
}

// One stripe of the code or the pattern. A wild one is an empty slot with a "?".
draw_stripe :: proc(x, y, height: f32, stripe: u8, brightness, alpha: f32, wild_glow: f32 = 0) {
	box := rl.Rectangle{x + (PITCH - BAR) / 2, y, BAR, height}
	if stripe == barcode.UNKNOWN {
		rl.DrawRectangleRec(box, rl.Fade(barcode.EMPTY, alpha))
		edge := common.mix(barcode.FAINT, barcode.PALE, wild_glow)
		rl.DrawRectangleLinesEx(box, 2, rl.Fade(common.shade(edge, brightness), alpha * 0.8))
		text_centred("?", x + PITCH / 2, y + height / 2 - 22, 50, rl.Fade(common.shade(edge, brightness), alpha))
		return
	}
	rl.DrawRectangleRec(box, rl.Fade(common.shade(barcode.colour_of(stripe), brightness), alpha))
}

// "=" or "≠" on a dark disc.
draw_verdict :: proc(centre: rl.Vector2, equal: bool, size: f32) {
	rl.DrawCircleV(centre, 15 * size, barcode.VOID)
	rl.DrawCircleLinesV(centre, 15 * size, rl.WHITE if !equal else barcode.PALE)
	colour := barcode.PALE if equal else rl.WHITE
	half := 7 * size
	rl.DrawLineEx(centre + {-half, -3.5 * size}, centre + {half, -3.5 * size}, 3, colour)
	rl.DrawLineEx(centre + {-half, 3.5 * size}, centre + {half, 3.5 * size}, 3, colour)
	if !equal {
		rl.DrawLineEx(centre + {-4 * size, 9 * size}, centre + {4 * size, -9 * size}, 3, colour)
	}
}

draw_scene :: proc(scene: Scene, t: f64) {
	rl.ClearBackground(barcode.VOID)
	stripes := scene.stripes
	count := len(stripes)
	x0 := f32(common.WINDOW_WIDTH - count * PITCH) / 2

	current := 0
	for current + 1 < len(scene.steps) && scene.steps[current + 1].start <= t {
		current += 1
	}
	step := scene.steps[current]
	u := f32(clamp((t - step.start) / step.lasts, 0, 1))
	since := f32(max(t - step.start, 0))
	length := step.length
	success := step.kind == .Success

	// How far the slot being checked has lifted out of the row.
	lift: f32
	#partial switch step.kind {
	case .Lift:
		lift = common.smoothstep(0, 1, u)
	case .Wild, .Reference, .Match, .Clash:
		lift = 1
	case .Settle, .Reject:
		lift = 1 - common.smoothstep(0.3, 1, u)
	}
	frame_alpha: f32 = 1
	#partial switch step.kind {
	case .Intro:
		frame_alpha = common.smoothstep(0, 0.6, u)
	case .Reject:
		frame_alpha = 1 - common.smoothstep(0.2, 1, u)
	}

	// The ending: the pattern repeats under the code, then fills in the wild stripes.
	repeats := common.smoothstep(1.0, 3.0, since) if success else 0
	filled := common.smoothstep(3.4, 5.0, since) if success else 0

	// What has been learned about each stripe of the slot being checked.
	reference := -1
	visited := make([]f32, count, context.temp_allocator) // how far each wild has been passed
	if step.slot >= 0 {
		for j in step.group ..= current {
			other := scene.steps[j]
			done: f32 = 1 if j < current else u
			#partial switch other.kind {
			case .Reference:
				reference = other.at
			case .Wild:
				visited[other.at] = done
			}
		}
	}

	// Marks where the code divides into repeats of this length.
	for edge := 0; edge <= count; edge += length {
		x := x0 + f32(edge) * PITCH
		rl.DrawRectangleRec({x - 1, TAPE_TOP - 14, 2, TAPE_HEIGHT + 58}, rl.Fade(barcode.FAINT, 0.8 * frame_alpha))
	}

	// The code, each stripe numbered by its place.
	for stripe, i in stripes {
		in_slot := step.slot >= 0 && i % length == step.slot
		raise := lift if in_slot else 0
		brightness := 1 - 0.68 * lift * (0 if in_slot else 1)
		x := x0 + f32(i) * PITCH
		y := TAPE_TOP - LIFT * raise
		draw_stripe(x, y, TAPE_HEIGHT, stripe, brightness, 1, visited[i])
		if stripe == barcode.UNKNOWN && filled > 0 {
			// The pattern says what this wild stripe must have been.
			colour := barcode.colour_of(slot_colour(stripes, length, i % length))
			rl.DrawRectangleRec({x + (PITCH - BAR) / 2, y, BAR, TAPE_HEIGHT}, rl.Fade(colour, 0.62 * filled))
			text_centred("?", x + PITCH / 2, y + TAPE_HEIGHT / 2 - 22, 50, rl.Fade(barcode.VOID, 0.5 * filled))
		}
		if i == reference {
			rl.DrawRectangleLinesEx({x + (PITCH - BAR) / 2 - 4, y - 4, BAR + 8, TAPE_HEIGHT + 8}, 2, rl.Fade(barcode.PALE, lift))
		}
		label := common.mix(barcode.FAINT, barcode.PALE, raise)
		text_centred(fmt.ctprintf("%d", i), x + PITCH / 2, TAPE_TOP + TAPE_HEIGHT + 12, 20, common.shade(label, brightness))
	}

	// The comparisons made so far in this slot: an arc from the reference to each
	// readable stripe after it.
	if step.slot >= 0 && reference >= 0 {
		top := TAPE_TOP - LIFT * lift - 8
		from_x := x0 + (f32(reference) + 0.5) * PITCH
		for j in step.group ..= current {
			other := scene.steps[j]
			if other.kind != .Match && other.kind != .Clash {
				continue
			}
			done: f32 = 1 if j < current else u
			clash := other.kind == .Clash
			if clash {
				done = clamp(since / 0.85, 0, 1)
			}
			reach := clamp(done / 0.6, 0, 1)
			to_x := x0 + (f32(other.at) + 0.5) * PITCH
			height := min(24 + (to_x - from_x) * 0.085, 96)
			colour := rl.WHITE if clash else barcode.PALE
			fade := lift if step.kind != .Clash else 1
			SEGMENTS :: 40
			previous := rl.Vector2{from_x, top}
			for k in 1 ..= int(reach * SEGMENTS) {
				f := f32(k) / SEGMENTS
				point := rl.Vector2{from_x + (to_x - from_x) * f, top - height * math.sin(f * math.PI)}
				rl.DrawLineEx(previous, point, 4 if clash else 3, rl.Fade(colour, fade))
				previous = point
			}
			if done > 0.6 && fade > 0.5 {
				pop := 1 + 0.5 * math.exp(-(done - 0.6) * 14)
				draw_verdict({(from_x + to_x) / 2, top - height}, !clash, pop)
			}
			if clash && done > 0.6 {
				// The pair that disagrees, boxed in white.
				flash := math.exp(-(since - 0.5) * 3)
				for at in ([2]int{reference, other.at}) {
					box := rl.Rectangle{x0 + f32(at) * PITCH + (PITCH - BAR) / 2 - 5, TAPE_TOP - LIFT * lift - 5, BAR + 10, TAPE_HEIGHT + 10}
					rl.DrawRectangleRec(box, rl.Fade(rl.WHITE, 0.5 * clamp(flash, 0, 1) * fade))
					rl.DrawRectangleLinesEx(box, 4, rl.Fade(rl.WHITE, fade))
				}
			}
		}
	}

	// The pattern being built, under the first repeat; at the end, under all of them.
	for copy in 0 ..< (count + length - 1) / length {
		alpha := frame_alpha
		if copy > 0 {
			alpha = common.smoothstep(0, 1, repeats * 2 - f32(copy) * 0.3)
			if alpha <= 0 {
				continue
			}
		}
		for slot in 0 ..< length {
			if copy * length + slot >= count {
				break
			}
			x := x0 + f32(copy * length + slot) * PITCH
			box := rl.Rectangle{x + (PITCH - BAR) / 2, PATTERN_TOP, BAR, PATTERN_HEIGHT}
			rl.DrawRectangleLinesEx(box, 2, rl.Fade(barcode.FAINT, 0.7 * alpha))

			settled: f32
			switch {
			case success || slot < step.slot:
				settled = 1
			case slot == step.slot && step.kind == .Settle:
				settled = common.smoothstep(0, 0.7, u)
			}
			if settled > 0 {
				drop := (1 - settled) * 40
				draw_stripe(x, PATTERN_TOP - drop, PATTERN_HEIGHT, slot_colour(stripes, length, slot), 1, settled * alpha)
			}
			if slot == step.slot && (step.kind == .Reject || (step.kind == .Clash && since > 0.5)) {
				middle := rl.Vector2{x + PITCH / 2, PATTERN_TOP + PATTERN_HEIGHT / 2}
				rl.DrawLineEx(middle - {15, 15}, middle + {15, 15}, 5, rl.Fade(rl.WHITE, alpha))
				rl.DrawLineEx(middle - {15, -15}, middle + {15, -15}, 5, rl.Fade(rl.WHITE, alpha))
			}
		}
	}
	guard := rl.Fade(barcode.PALE, 0.85 * frame_alpha)
	pattern_end := f32(length) + (f32(count) - f32(length)) * repeats
	barcode.draw_guard(x0 - 13, PATTERN_TOP, PATTERN_TOP + PATTERN_HEIGHT + 24, guard)
	barcode.draw_guard(x0 + pattern_end * PITCH + 6, PATTERN_TOP, PATTERN_TOP + PATTERN_HEIGHT + 24, guard)

	// The scanner reads the finished code.
	if success && since > 5.4 {
		reach := common.smoothstep(5.4, 7.4, since)
		y: f32 = TAPE_TOP + TAPE_HEIGHT / 2
		rl.BeginBlendMode(.ADDITIVE)
		barcode.draw_laser({x0 - 13, y}, {x0 - 13 + (f32(count) * PITCH + 26) * reach, y}, 0.85 + 0.15 * math.sin(f32(t) * 40))
		rl.EndBlendMode()
	}

	won := common.smoothstep(0, 0.5, since) if success else 0
	barcode.draw_counter(length, common.WINDOW_WIDTH / 2, COUNTER_Y, 100, common.mix(barcode.PALE, barcode.MATCH, won))
}

main :: proc() {
	common.open_window("Advent of Code 2026, Day 4: which stripes must match")
	defer rl.CloseWindow()

	scene := build_scene()
	moments := make([dynamic]f64)
	seen: [Kind]int
	for step in scene.steps {
		seen[step.kind] += 1
		// A frame late in the first two of each kind of step, and in the last clash.
		if seen[step.kind] <= 2 && step.kind != .Success {
			append(&moments, step.start + step.lasts * 0.85)
		}
	}
	last := scene.steps[len(scene.steps) - 1]
	append(&moments, last.start - 0.1, last.start + 2.2, last.start + 4.6, last.start + 7)
	common.run("day04_match", last.start + ENDING - 5, moments[:], scene, draw_scene)
}
