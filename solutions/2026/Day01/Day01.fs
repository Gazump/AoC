module Day01

let part1 (input: string) : string = 
  let numbers =
    input
    |> Input.lines
    |> Array.map int

  let top3 = 
    numbers
    |> Array.countBy id
    |> Array.fold (fun largest item ->
        item :: largest
        |> List.sortByDescending snd
        |> List.truncate 3) []

  let answer = top3 |> List.map fst |> List.reduce (*)

  string answer

let part2 (input: string) : string = 
  let numbers =
    input
    |> Input.lines
    |> Array.map int

  let bottom3 = 
    numbers
    |> Array.countBy id
    |> Array.fold (fun smallest item ->
        item :: smallest
        |> List.sortBy snd
        |> List.truncate 3) []

  let answer = bottom3 |> List.map fst |> List.reduce (*)

  string answer
