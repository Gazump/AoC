# Advent of Code

Two streams, kept deliberately separate:

| Stream | Folder | Who writes it | Language |
| --- | --- | --- | --- |
| Solutions | [`solutions/`](solutions/) | Me, by hand | F# (see [solutions/README.md](solutions/README.md)) |
| Visualizations | [`viz/`](viz/) | AI-assisted | [Odin](https://odin-lang.org/) + raylib |

A day's visualization is only built **after** I have solved that day myself, because a
visualization necessarily contains a solution.

## Visualizations

### Day 1: Dusty Shed

Every container ID gets its own stack; the three most common and the three rarest are
picked out as the crates arrive.

![Day 1: crates onto shelves](media/day01_shelves.gif)

### Day 2: Fulminating Farmland

The robot's program is reordered, then the robot runs along the line of waypoints,
folded here into a field. Each stop lights up, so the reordered program paints the
field in bands.

![Day 2: the field from above](media/day02_field.gif)

### Day 3: Foggy Forest

Which trees are real? The train pulls in beside the forest and surveys it twice: once
for squares lined up with the map, once for squares at an angle. A tree at a corner of
any square was planted and is cut to a stump; the few in no square are left standing.

![Day 3: the survey](media/day03_survey.gif)

### Day 4

Part two on a small made-up barcode. For each pattern length, the stripes that would
share a slot lift out and are compared with the first readable one; `?` stripes are
wild. One mismatch throws the length out, and the first length with none is the answer.

![Day 4: which stripes must match](media/day04_match.gif)

More visualizations, and how to run or record them, are in [viz/README.md](viz/README.md).

## Layout

```
solutions/<year>/DayNN/   my own solutions: one F# project per year, a folder per day
media/                    GIFs shown in this README
viz/common/               shared Odin helpers (input loading, window setup)
viz/template/             starter visualization to copy
viz/<year>/dayNN/         one Odin program per visualized day
inputs/<year>/dayNN.txt   puzzle inputs, shared by both streams (git-ignored)
```

## Puzzle inputs

Advent of Code asks that puzzle inputs and puzzle text are not redistributed, so
`inputs/` is git-ignored and puzzle descriptions are never committed. Inputs live at
`inputs/<year>/dayNN.txt` (for example `inputs/2026/day01.txt`). The F# runner downloads
them automatically given a session cookie; see [solutions/README.md](solutions/README.md).

## Running a visualization

Requires the Odin compiler (which on Windows needs the MSVC build tools and Windows SDK
to link). Run from the repository root so the `inputs/` path resolves:

```powershell
odin run viz/template
```

See [viz/README.md](viz/README.md) for details.
