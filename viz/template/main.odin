// Starter visualization: reveals the puzzle input as a character grid.
// Copy this folder to viz/<year>/dayNN/ and build the real visualization from it.
//
// Run from the repository root:
//   odin run viz/template -out:build/template.exe
package main

import "core:fmt"
import rl "vendor:raylib"

import "../common"

YEAR :: 2026
DAY :: 1

CELL :: 12 // pixel size of one input character
MARGIN :: 40
CELLS_PER_SECOND :: 400

main :: proc() {
	common.open_window("Advent of Code")
	defer rl.CloseWindow()

	text, ok := common.read_input(YEAR, DAY)
	lines: []string
	if ok {
		lines = common.read_lines(text)
	}

	for !rl.WindowShouldClose() {
		// Space restarts the animation.
		@(static) start: f64
		if rl.IsKeyPressed(.SPACE) {
			start = rl.GetTime()
		}
		revealed := int((rl.GetTime() - start) * CELLS_PER_SECOND)

		rl.BeginDrawing()
		rl.ClearBackground(common.BACKGROUND)

		if !ok {
			message := fmt.ctprintf("Missing input: %s", common.input_path(YEAR, DAY))
			rl.DrawText(message, MARGIN, MARGIN, 24, common.GOLD)
			rl.DrawText("Run from the repository root.", MARGIN, MARGIN + 36, 20, common.DIM)
		} else {
			draw_grid(lines, revealed)
			rl.DrawText("SPACE: restart", MARGIN, common.WINDOW_HEIGHT - 30, 16, common.DIM)
		}

		rl.EndDrawing()
		free_all(context.temp_allocator)
	}
}

// Draws one square per non-blank input character, up to `revealed` cells.
draw_grid :: proc(lines: []string, revealed: int) {
	count := 0
	for line, row in lines {
		for ch, col in line {
			if count >= revealed {
				return
			}
			count += 1

			x := i32(MARGIN + col * CELL)
			y := i32(MARGIN + row * CELL)
			if x > common.WINDOW_WIDTH - MARGIN || y > common.WINDOW_HEIGHT - MARGIN {
				continue
			}

			color: rl.Color
			switch ch {
			case ' ', '.':
				color = common.DIM
			case '0' ..= '9':
				color = common.GOLD
			case:
				color = common.GREEN
			}
			rl.DrawRectangle(x, y, CELL - 2, CELL - 2, color)
		}
	}
}
