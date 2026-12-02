# Solutions (F#)

My own, hand-written solutions. No AI-written solution code in this folder; only the
project scaffolding (runner and input loading) was generated.

One .NET project per year, so another language can be tried in a different year.

## Running

From the repository root, with the input saved as `inputs/2026/day01.txt`:

```powershell
dotnet run --project solutions/2026 -- 1
```

Pass a file as a second argument to run against something else, such as an example
saved under `inputs/` (which is git-ignored):

```powershell
dotnet run --project solutions/2026 -- 1 inputs/2026/day01.example.txt
```

Add `-c Release` before the `--` when a slow solution needs optimised code.

## Adding a day

1. Create `2026/DayNN.fs` as `module DayNN` with `part1` and `part2`, each taking the
   input text and returning the answer as a string (use `string` on a number).
2. Add `<Compile Include="DayNN.fs" />` to `2026/Aoc2026.fsproj`, above `Program.fs`.
   F# compiles files in the listed order.
3. Register it in the `days` map in `2026/Program.fs`.

## Layout

- `2026/Input.fs` locates and reads input files; `Input.lines` splits text into lines.
- `2026/Program.fs` is the runner: picks the day, loads input, times each part.
- `2026/DayNN.fs` one module per day.

To try things interactively, `dotnet fsi` starts the F# REPL.
