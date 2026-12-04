module Day04

let doesThisLengthWork (l: int, s: string) =
  seq { 0 .. l - 1 }
  |> Seq.forall (fun slot ->
    seq { slot .. l .. s.Length - 1 }
    |> Seq.map (fun i -> s.[i])
    |> Seq.filter ((<>) '?')
    |> Seq.distinct
    |> Seq.truncate 2
    |> Seq.length <= 1)

let shortestPatternLength (line: string) =
  let uniqueCount = max 1 (line |> Seq.filter ((<>) '?') |> Set.ofSeq |> Set.count)

  seq { uniqueCount .. line.Length }
  |> Seq.find (fun l -> doesThisLengthWork (l, line))

let part1 (input: string) =
  input.Split '\n'
  |> Seq.sumBy shortestPatternLength
  |> string

let part2 (input: string) = 
  input.Replace("\n", "")
  |> shortestPatternLength
  |> string
