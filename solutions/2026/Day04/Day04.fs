module Day04

let doesThisLengthWork (l: int, s: string) =
  s
  |> Seq.indexed
  |> Seq.filter (fun (_, c) -> c <> '?')
  |> Seq.groupBy (fun (i, _) -> i % l)
  |> Seq.forall (fun (_, group) ->
    group |> Seq.map snd |> Seq.distinct |> Seq.length <= 1)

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
