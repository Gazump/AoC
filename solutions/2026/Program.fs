/// Runner.
///   dotnet run -- <day> [input file]   run a day
///   dotnet run -- new <day>            create a day's folder, stub and blank example
module Program

open System
open System.Diagnostics
open System.IO
open System.Reflection
open System.Runtime.ExceptionServices
open System.Text.RegularExpressions

type Part = string -> string

/// Wraps a day's part1/part2 function so it can be called without knowing its module
/// at compile time. Whatever it returns is turned into text with `string`.
let private toPart (method: MethodInfo) : Part =
    fun input ->
        try
            method.Invoke(null, [| box input |]) |> string
        with :? TargetInvocationException as ex when not (isNull ex.InnerException) ->
            // Rethrow the solution's own exception with its original stack trace.
            ExceptionDispatchInfo.Capture(ex.InnerException).Throw()
            ""

/// Days are discovered by name: any module called DayNN with part1 and part2
/// functions that take the input text. Nothing needs registering.
let private days: Map<int, Part * Part> =
    Assembly.GetExecutingAssembly().GetTypes()
    |> Array.choose (fun t ->
        let name = Regex.Match(t.Name, @"^Day(\d\d)$")

        match name.Success, t.GetMethod "part1", t.GetMethod "part2" with
        | true, part1, part2 when not (isNull part1) && not (isNull part2) ->
            Some(int name.Groups[1].Value, (toPart part1, toPart part2))
        | _ -> None)
    |> Map.ofArray

let private run (label: string) (part: Part) (input: string) =
    let timer = Stopwatch.StartNew()
    let answer = part input
    printfn "%s: %s  (%.1f ms)" label answer timer.Elapsed.TotalMilliseconds

let private usage () =
    let known = days |> Map.keys |> Seq.map string |> String.concat ", "
    eprintfn "Usage: dotnet run -- <day> [input file]   run a day"
    eprintfn "       dotnet run -- new <day>            create a new day"
    eprintfn "Days available: %s" known
    1

/// Creates a day's folder with a solution stub and a blank example.txt.
/// Existing files are left untouched.
let private createDay (day: int) =
    let folder = Input.dayFolder day
    let name = sprintf "Day%02d" day
    Directory.CreateDirectory folder |> ignore

    let create (fileName: string) (content: string) =
        let file = Path.Combine(folder, fileName)

        if File.Exists file then
            printfn "Kept existing %s" file
        else
            File.WriteAllText(file, content)
            printfn "Created %s" file

    let stub =
        String.concat
            "\n"
            [ sprintf "module %s" name
              ""
              "let part1 (input: string) = \"TODO\""
              ""
              "let part2 (input: string) = \"TODO\""
              "" ]

    create (name + ".fs") stub
    create "example.txt" ""
    0

let private runDay (day: int) (parts: Part * Part) (fileArg: string option) =
    // An explicit file (e.g. example.txt) overrides the day's real input. It is
    // looked up as given first, then inside the day's own folder.
    let file =
        match fileArg with
        | Some name ->
            let inDayFolder = Path.Combine(Input.dayFolder day, name)

            if File.Exists name then Ok name
            elif File.Exists inDayFolder then Ok inDayFolder
            else Error(sprintf "Input not found: %s" name)
        | None -> Input.ensure day

    match file with
    | Error message ->
        eprintfn "%s" message
        1
    | Ok file ->
        let input = Input.readFile file
        printfn "Day %d" day
        run "Part 1" (fst parts) input
        run "Part 2" (snd parts) input
        0

let private (|Day|_|) (text: string) =
    match Int32.TryParse text with
    | true, n when n >= 1 && n <= 25 -> Some n
    | _ -> None

[<EntryPoint>]
let main argv =
    match List.ofArray argv with
    | [ "new"; Day day ] -> createDay day
    | Day day :: rest when rest.Length <= 1 ->
        match Map.tryFind day days with
        | Some parts -> runDay day parts (List.tryHead rest)
        | None ->
            eprintfn "Day %d does not exist yet. Create it with: dotnet run -- new %d" day day
            1
    | _ -> usage ()
