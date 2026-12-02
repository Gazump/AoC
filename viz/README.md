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
odin run viz/template -out:build/template.exe
```

## Adding a day

1. Copy `viz/template/` to `viz/<year>/dayNN/`.
2. Set `YEAR` and `DAY` at the top of `main.odin`, and fix the `common` import path
   (`../../common` from a year/day folder).
3. Save the input as `inputs/<year>/dayNN.txt`.

## Layout

- `common/` shared helpers: input loading, window setup, palette.
- `template/` starter that draws the input as an animated character grid.
- `<year>/dayNN/` one program per visualized day.
