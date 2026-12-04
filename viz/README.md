# Visualizations (Odin + raylib)

AI-assisted visualizations of Advent of Code puzzles, one program per day.

## Setup

1. Install Odin: `winget install odin-lang.Odin` or a release from
   <https://odin-lang.org/docs/install/>.
2. On Windows, Odin links with MSVC, so the "Desktop development with C++" workload
   (MSVC build tools + Windows SDK) must be installed.
3. raylib needs no install: it ships with the compiler as `vendor:raylib`.

## Running

From the repository root:

```powershell
odin run viz/template
```

## Adding a day

1. Copy `viz/template/` to `viz/<year>/dayNN/`.
2. Set `YEAR` and `DAY` at the top of `main.odin`, and fix the `common` import path
   (`../../common` from a year/day folder).
3. Save the input as `inputs/<year>/dayNN.txt`.

## Layout

- `common/` shared helpers: input loading, window setup, palette.
- `template/` starter that draws the input as an animated character grid.
- `2026/day03/forest/` is not a program either: it holds the Day 3 square-finding logic
  and neon drawing shared by that day's three visualizations.
- `2026/day02/farm/` is not a program: it holds the Day 2 puzzle logic, colours and
  timing shared by that day's three visualizations.
- `2026/day04/barcode/` is not a program: it holds the Day 4 pattern search, timing and
  barcode drawing shared by that day's visualizations.
- `<year>/dayNN/` one program per visualized day, or one subfolder per program when a
  day has several (for example `2026/day01/shelves/` and `2026/day01/torch/`).

## Visualizations so far

| Day | Program | What it shows |
| --- | --- | --- |
| 2026 day 1 | `odin run viz/2026/day01/shelves` | Crates drop onto a stack per ID, building a histogram; the three tallest and three shortest stacks are highlighted. |
| 2026 day 1 | `odin run viz/2026/day01/torch` | A torch sweeps the dark shed counting crates; at the end only the most common and rarest IDs stay lit. |
| 2026 day 2 | `odin run viz/2026/day02/rover` | Side view of the farm in a storm: program chips fly into their new order, then the robot drives the waypoint posts doing each job. |
| 2026 day 2 | `odin run viz/2026/day02/orbit` | The waypoint line wound into a ring of six stations; the program is a spiral of beads that slide into colour bands and fire at the stations. |
| 2026 day 2 | `odin run viz/2026/day02/field` | The waypoint line folded into a field seen from above; each stop lights up, so the reordered program paints the field in bands. |
| 2026 day 2 | `odin run viz/2026/day02/orbit -- --part1` | The orbit for part one: the program is run exactly as written, with no reordering. |
| 2026 day 3 | `odin run viz/2026/day03/cycles` | Part two as a neon game grid: a light cycle rides round every square that has a tree at each corner. |
| 2026 day 3 | `odin run viz/2026/day03/arena` | The same grid in 3D with a circling camera; each square throws up walls of light, smallest first. |
| 2026 day 3 | `odin run viz/2026/day03/scanner` | How the squares are found: six tests in slow motion, then a scan line that tests every pair of trees. |
| 2026 day 3 | `odin run viz/2026/day03/survey` | Which trees are real? The train pulls in beside the forest, seen at an angle, and surveys it in two passes. Trees at a corner of any square are cut to stumps; the ones in no square are left standing. |
| 2026 day 4 | `odin run viz/2026/day04/match` | Part two on a small made-up code with a pattern five long. For each length from 3 up, the stripes that would share a slot lift out, numbered by position, and are compared to the first readable one: `=` or `≠`, with `?` stripes wild. |
| 2026 day 4 | `odin run viz/2026/day04/reader` | Part two close up: the start of the barcode with the same code one pattern length further on underneath. A reading head runs along until two stripes in a column clash; at the right length every repeat stacks up and fuses into the finished barcode. |
| 2026 day 4 | `odin run viz/2026/day04/stack` | The code cut into strips of the length being tested and stacked, with the barcode that length would print underneath: a bar only where a whole column is one colour. |
| 2026 day 4 | `odin run viz/2026/day04/drum` | The same test in 3D: the code wound onto a drum, one pattern length per turn. The drum grows a stripe at a time until the columns agree, then turns once under the scanner's beam. |

Keys in all of them: SPACE restarts, ENTER skips to the end, P pauses.

## Saving a GIF

Programs accept `--record`, which renders the whole animation frame by frame and saves
it as `captures/<name>.gif` (git-ignored). It needs `ffmpeg` on the PATH.

```powershell
odin run viz/2026/day01/shelves -- --record
```

Recording takes about half a minute; the window shows progress along its bottom edge.
The shelves GIF is about 2.5 MB. The torch one is about 20 MB because of its soft
lighting, so convert that to video if it needs to be small.

Add `--mp4` as well to save a video instead of a GIF:

```powershell
odin run viz/2026/day03/arena -- --record --mp4
```

Use that for busy scenes. The Day 3 visualizations are hundreds of megabytes as GIFs
but 13 to 45 MB as video.

## Checking a visualization without watching it

Programs accept `--shots`, which saves still frames of fixed moments into the
git-ignored `captures/` folder and exits:

```powershell
odin run viz/2026/day01/torch -- --shots
```
