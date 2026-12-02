/// Finds, downloads and reads puzzle inputs. Inputs are cached in the repository's
/// git-ignored inputs/ folder, so each one is downloaded at most once.
module Input

open System
open System.IO
open System.Net
open System.Net.Http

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

/// Full path of a day's solution folder, e.g. solutions/2026/Day01.
let dayFolder (day: int) =
    Path.Combine(repoRoot, "solutions", string year, sprintf "Day%02d" day)

let private sessionFile = Path.Combine(repoRoot, ".aoc-session")

/// The Advent of Code session cookie, from the AOC_SESSION environment variable or
/// the git-ignored .aoc-session file at the repository root.
let private session () =
    match Environment.GetEnvironmentVariable "AOC_SESSION" with
    | null
    | "" -> if File.Exists sessionFile then Some(File.ReadAllText(sessionFile).Trim()) else None
    | value -> Some(value.Trim())

/// Advent of Code asks automated clients to identify themselves. Set AOC_USER_AGENT
/// to something that names you (a repository URL or contact address).
let private userAgent () =
    match Environment.GetEnvironmentVariable "AOC_USER_AGENT" with
    | null
    | "" -> "aoc-input-fetcher (personal use, downloads each input once)"
    | value -> value

let private download (day: int) (cookie: string) : Result<string, string> =
    use client = new HttpClient()
    let url = sprintf "https://adventofcode.com/%d/day/%d/input" year day
    use request = new HttpRequestMessage(HttpMethod.Get, url)
    request.Headers.TryAddWithoutValidation("Cookie", "session=" + cookie) |> ignore
    request.Headers.TryAddWithoutValidation("User-Agent", userAgent ()) |> ignore

    try
        use response = client.Send request
        use reader = new StreamReader(response.Content.ReadAsStream())
        let body = reader.ReadToEnd()

        match response.StatusCode with
        | HttpStatusCode.OK -> Ok body
        | HttpStatusCode.NotFound -> Error(sprintf "Day %d is not available yet (%s)." day url)
        | HttpStatusCode.BadRequest
        | HttpStatusCode.InternalServerError ->
            Error "Advent of Code rejected the session cookie. It may have expired: log in again and update it."
        | status -> Error(sprintf "Download failed with HTTP %d: %s" (int status) (body.Trim()))
    with ex ->
        Error(sprintf "Download failed: %s" ex.Message)

/// Returns the path of a day's input, downloading and caching it first if needed.
let ensure (day: int) : Result<string, string> =
    let file = path day

    if File.Exists file then
        Ok file
    else
        match session () with
        | None ->
            Error(
                sprintf
                    "No input at %s and no session cookie to download it.\nPut your cookie in %s or the AOC_SESSION environment variable."
                    file
                    sessionFile
            )
        | Some cookie ->
            download day cookie
            |> Result.map (fun body ->
                Directory.CreateDirectory(Path.GetDirectoryName file) |> ignore
                File.WriteAllText(file, body)
                printfn "Downloaded input to %s" file
                file)

/// Reads a file as one string, with Windows line endings normalised and the
/// trailing newline removed.
let readFile (file: string) =
    File.ReadAllText(file).Replace("\r\n", "\n").TrimEnd('\n')

/// Splits input text into lines.
let lines (text: string) = text.Split('\n')
