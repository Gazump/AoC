# Advent of Code repo: rules for AI assistants

This repo has two streams with different rules.

## `solutions/` is the user's own work

- Solutions are F#, one .NET project per year (`solutions/<year>/`, with `DayNN/DayNN.fs` per day).
- Do not write, complete, fix or refactor solution code in `solutions/`. The runner
  (`Program.fs`) and input helper (`Input.fs`) are scaffolding and may be maintained.
- Do not reveal puzzle answers, algorithms or hints for a day unless the user explicitly
  asks for a hint on that day. If they ask for a hint, give the smallest nudge that helps.
- Language questions (syntax, tooling, idioms, error messages) are fine to answer, using
  examples that are not the puzzle's solution.

## `viz/` is AI-assisted

- Visualizations are written in Odin using `vendor:raylib` (ships with the compiler).
- Only build a visualization for a day the user has already solved. A visualization
  contains a solution, so check `solutions/<year>/DayNN/DayNN.fs` exists and is more than a stub, or ask first.
- One program per day in `viz/<year>/dayNN/`, starting from `viz/template/`.
  Shared helpers go in `viz/common/`. A day with several visualizations uses one
  subfolder per program (`viz/<year>/dayNN/<name>/`).
- Drive animations from a single time value so any moment can be drawn directly, and
  support `--shots` (see `common.shots_requested`) to save still frames to `captures/`.
  Build with `-vet`, run with `--shots`, and look at the frames before calling it done.
  New programs should use `common.run`, which provides playback, `--shots` and `--record`.
- Programs are run from the repository root and read `inputs/<year>/dayNN.txt`.

## Commits

- Commit as the user only. No `Co-Authored-By` trailers, no "Generated with" lines and
  no mention of AI tools in commit messages or pull request descriptions.

## Never commit

- Puzzle inputs (`inputs/` is git-ignored), example inputs or puzzle description text.
- The session cookie (`.aoc-session`, `AOC_SESSION`). Never read, print or transmit it.
- Answers are submitted by the user manually; never submit to adventofcode.com.
