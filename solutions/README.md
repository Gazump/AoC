# Solutions (F#)

My own, hand-written solutions. No AI-written solution code in this folder; only the
project scaffolding (runner and input loading) was generated.

One .NET project per year, so another language can be tried in a different year.
Each day has its own folder.

## Running

From the repository root:

```powershell
dotnet run --project solutions/2026 -- 1
```

The day's input is downloaded on first run (see below) and cached as
`inputs/2026/day01.txt`. Answers are submitted by hand on the website.

To run against an example instead, save it as `example.txt` in the day's folder
(example files are git-ignored, as they are puzzle text) and name it:

```powershell
dotnet run --project solutions/2026 -- 1 example.txt
```

Add `-c Release` before the `--` when a slow solution needs optimised code.

## Automatic input download

Advent of Code has no API keys; it identifies you by the `session` cookie your browser
holds after logging in. To find it: log in at <https://adventofcode.com>, open the
browser's developer tools (F12), go to Application (Chrome/Edge) or Storage (Firefox),
then Cookies, and copy the value of `session`.

Provide it in either of these ways:

- Save the value, on its own, in a file named `.aoc-session` at the repository root
  (git-ignored), or
- set the `AOC_SESSION` environment variable.

The cookie is a login credential: never commit or share it. It lasts about a month,
so if downloads start failing, copy a fresh one.

Each input is downloaded once and then read from `inputs/`. Advent of Code also asks
automated clients to identify themselves; set the `AOC_USER_AGENT` environment variable
to a repository URL or contact address to do so.

## Adding a day

1. Create `2026/DayNN/DayNN.fs` as `module DayNN` with `part1` and `part2`, each taking
   the input text and returning the answer as a string (use `string` on a number).
2. Add `<Compile Include="DayNN/DayNN.fs" />` to `2026/Aoc2026.fsproj`, above
   `Program.fs`. F# compiles files in the listed order.
3. Register it in the `days` map in `2026/Program.fs`.

## Layout

- `2026/Input.fs` downloads, locates and reads inputs; `Input.lines` splits into lines.
- `2026/Program.fs` is the runner: picks the day, loads input, times each part.
- `2026/DayNN/` one folder per day: `DayNN.fs`, plus any examples or notes.

To try things interactively, `dotnet fsi` starts the F# REPL.
