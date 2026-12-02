module Day02

let map = Map [ ('r', 0); ('o', 1); ('y', 2); ('g', 3); ('b', 4); ('v', 5) ]
let run (input: string, map: Map<char, int>) =
  let mutable dist = 0
  let mutable current = 0

  for c in input do
    let this = map[c]
    let mutable diff = this - current

    if diff <= 0 then diff <- diff + 6
    dist <- dist + diff

    current <- map[c]

  string dist

let part1 (input: string) = 
  run(input, map)

let part2 (input: string) = 
  let order = "rvbgyo"

  let sorted = 
    input
    |> Seq.sortBy (fun c -> order.IndexOf c)
    |> Seq.toArray
    |> System.String  

  run(sorted, map)

