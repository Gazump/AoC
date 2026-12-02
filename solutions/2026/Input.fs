/// Finds and reads puzzle inputs from the repository's git-ignored inputs/ folder.
module Input

open System.IO

let private year = 2026

/// The repository root: the nearest folder at or above the working directory that
/// contains inputs/. This lets the project run from the root or from its own folder.
let private repoRoot =
    let rec find (dir: DirectoryInfo) =
        if isNull dir then
            failwith "Could not find an inputs/ folder above the working directory."
        elif Directory.Exists(Path.Combine(dir.FullName, "inputs")) then
            dir.FullName
        else
            find dir.Parent

    find (DirectoryInfo(Directory.GetCurrentDirectory()))

/// Full path of a day's input file, e.g. inputs/2026/day01.txt.
let path (day: int) =
    Path.Combine(repoRoot, "inputs", string year, sprintf "day%02d.txt" day)

/// Reads a file as one string, with Windows line endings normalised and the
/// trailing newline removed.
let readFile (file: string) =
    File.ReadAllText(file).Replace("\r\n", "\n").TrimEnd('\n')

/// Splits input text into lines.
let lines (text: string) = text.Split('\n')
