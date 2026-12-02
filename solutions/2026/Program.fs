/// Runner: `dotnet run -- <day> [input file]`.
module Program

open System
open System.Diagnostics
open System.IO

type Part = string -> string

/// Register each day here as it is added.
let days: Map<int, Part * Part> =
    Map [
        1, (Day01.part1, Day01.part2)
    ]

let private run (label: string) (part: Part) (input: string) =
    let timer = Stopwatch.StartNew()
    let answer = part input
    printfn "%s: %s  (%.1f ms)" label answer timer.Elapsed.TotalMilliseconds

let private usage () =
    let known = days |> Map.keys |> Seq.map string |> String.concat ", "
    eprintfn "Usage: dotnet run -- <day> [input file]"
    eprintfn "Days available: %s" known
    1

[<EntryPoint>]
let main argv =
    let day =
        match argv |> Array.tryHead |> Option.map Int32.TryParse with
        | Some(true, n) -> Some n
        | _ -> None

    match day |> Option.bind (fun n -> Map.tryFind n days |> Option.map (fun parts -> n, parts)) with
    | None -> usage ()
    | Some(n, (part1, part2)) ->
        // An explicit file (e.g. an example) overrides the day's real input.
        let file = if argv.Length > 1 then argv[1] else Input.path n

        if not (File.Exists file) then
            eprintfn "Input not found: %s" file
            1
        else
            let input = Input.readFile file
            printfn "Day %d" n
            run "Part 1" part1 input
            run "Part 2" part2 input
            0
