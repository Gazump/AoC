# Advent of Code

Two streams, kept deliberately separate:

| Stream | Folder | Who writes it | Language |
| --- | --- | --- | --- |
| Solutions | [`solutions/`](solutions/) | Me, by hand | F# (see [solutions/README.md](solutions/README.md)) |
| Visualizations | [`viz/`](viz/) | AI-assisted | [Odin](https://odin-lang.org/) + raylib |

A day's visualization is only built **after** I have solved that day myself, because a
visualization necessarily contains a solution.

## Layout

```
solutions/<year>/DayNN/   my own solutions: one F# project per year, a folder per day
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
