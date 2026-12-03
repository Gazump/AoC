// Day 3, "Foggy Forest": puzzle logic and the neon look shared by its visualizations.
//
// The input is a map of trees. Part two counts every square, at any angle, that has a
// tree at each of its four corners.
package forest

import "core:math"
import "core:strings"
import rl "vendor:raylib"

TITLE :: "DAY 3: FOGGY FOREST"

// The palette of a certain kind of computer world: light on black, in two team colours.
VOID :: rl.Color{2, 5, 12, 255}
GRIDLINE :: rl.Color{14, 52, 70, 255}
CYAN :: rl.Color{70, 225, 255, 255} // squares lined up with the map
ORANGE :: rl.Color{255, 140, 35, 255} // squares at an angle
PALE :: rl.Color{200, 240, 255, 255}
FAINT :: rl.Color{70, 110, 130, 255}

// A square with a tree at every corner. Corners are in map cells, in order round the
// square, starting from its anchor: the corner whose edge to the next one points
// right and not up, which makes each square turn up exactly once.
Square :: struct {
	corners: [4]rl.Vector2,
	side:    f32,
	tilted:  bool,
}

Forest :: struct {
	width, height: int,
	trees:         []rl.Vector2, // in map cells, sorted by column then row
	tree_at:       []bool, // width * height
	squares:       []Square,
	aligned:       int, // how many squares are lined up with the map
	tilted:        int, // how many are at an angle
}

has_tree :: proc(forest: Forest, x, y: int) -> bool {
	if x < 0 || y < 0 || x >= forest.width || y >= forest.height {
		return false
	}
	return forest.tree_at[y * forest.width + x]
}

parse :: proc(text: string) -> Forest {
	forest: Forest
	cleaned, _ := strings.replace_all(text, "\r", "")
	lines := strings.split(strings.trim_right(cleaned, "\n"), "\n")
	forest.height = len(lines)
	for line in lines {
		forest.width = max(forest.width, len(line))
	}

	forest.tree_at = make([]bool, forest.width * forest.height)
	for line, y in lines {
		for i in 0 ..< len(line) {
			forest.tree_at[y * forest.width + i] = line[i] == '#'
		}
	}
	trees := make([dynamic]rl.Vector2)
	for x in 0 ..< forest.width {
		for y in 0 ..< forest.height {
			if has_tree(forest, x, y) {
				append(&trees, rl.Vector2{f32(x), f32(y)})
			}
		}
	}
	forest.trees = trees[:]

	// Take every pair of trees as one edge, turn it through a right angle to find
	// where the other two corners would be, and see whether trees stand there.
	squares := make([dynamic]Square)
	for a in forest.trees {
		for b in forest.trees {
			dx, dy := int(b.x - a.x), int(b.y - a.y)
			if dx <= 0 || dy < 0 {
				continue
			}
			c := [2]int{int(b.x) - dy, int(b.y) + dx}
			d := [2]int{int(a.x) - dy, int(a.y) + dx}
			if has_tree(forest, c.x, c.y) && has_tree(forest, d.x, d.y) {
				square := Square {
					corners = {a, b, {f32(c.x), f32(c.y)}, {f32(d.x), f32(d.y)}},
					side    = math.sqrt(f32(dx * dx + dy * dy)),
					tilted  = dy != 0,
				}
				append(&squares, square)
				if square.tilted {
					forest.tilted += 1
				} else {
					forest.aligned += 1
				}
			}
		}
	}
	forest.squares = squares[:]
	return forest
}

colour_of :: proc(square: Square) -> rl.Color {
	return ORANGE if square.tilted else CYAN
}

// A point part of the way round a square's edge: 0 and 1 are both the anchor corner.
point_on :: proc(square: Square, around: f32) -> rl.Vector2 {
	edges := clamp(around, 0, 1) * 4
	edge := min(int(edges), 3)
	from := square.corners[edge]
	to := square.corners[(edge + 1) % 4]
	return from + (to - from) * (edges - f32(edge))
}

// A glowing line. Draw between rl.BeginBlendMode(.ADDITIVE) and rl.EndBlendMode() so
// overlapping light adds up. `strength` near 0 is a faint trace; 1 and over is lit.
neon_line :: proc(from, to: rl.Vector2, colour: rl.Color, strength: f32) {
	if strength > 0.25 {
		rl.DrawLineEx(from, to, 9, rl.Fade(colour, 0.07 * min(strength, 1.5)))
		rl.DrawLineEx(from, to, 4, rl.Fade(colour, 0.22 * min(strength, 1.5)))
	}
	rl.DrawLineEx(from, to, 1.4, rl.Fade(colour, min(strength, 1)))
	if strength > 0.8 {
		rl.DrawLineEx(from, to, 1, rl.Fade(rl.WHITE, min(strength - 0.6, 0.8)))
	}
}

// A glowing dot, for trees and the heads of things. Also wants additive blending.
neon_dot :: proc(centre: rl.Vector2, radius: f32, colour: rl.Color, strength: f32) {
	rl.DrawCircleV(centre, radius * 3, rl.Fade(colour, 0.12 * strength))
	rl.DrawCircleV(centre, radius * 1.7, rl.Fade(colour, 0.3 * strength))
	rl.DrawCircleV(centre, radius, rl.Fade(rl.WHITE, min(strength, 1)))
}

// A progress bar in the panel style: an outline that fills with light.
draw_meter :: proc(x, y, width: i32, label: cstring, value, out_of: int, colour: rl.Color) {
	rl.DrawText(label, x, y, 16, colour)
	count := rl.TextFormat("%d / %d", i32(value), i32(out_of))
	rl.DrawText(count, x + width - rl.MeasureText(count, 16), y, 16, PALE)
	rl.DrawRectangleLines(x, y + 22, width, 12, rl.Fade(colour, 0.5))
	filled := i32(f32(width - 4) * f32(value) / f32(max(out_of, 1)))
	rl.DrawRectangle(x + 2, y + 24, filled, 8, colour)
}
