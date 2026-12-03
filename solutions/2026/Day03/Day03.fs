module Day03

let parseTrees (input: string) : Set<int * int> =
  input.Split('\n')
  |> Seq.mapi (fun y line ->
    line.TrimEnd('\r')
    |> Seq.indexed
    |> Seq.filter (fun (_, c) -> c = '#') 
    |> Seq.map (fun (x, _) -> (x, y)))
  |> Seq.concat
  |> Set.ofSeq

let isSquare (trees) (x, y) (x2, y2) (x3, y3) (x4, y4) =
  Set.contains (x3, y3) trees && Set.contains (x4, y4) trees

let part1 (input: string) =
  let trees = parseTrees input
  let mutable count = 0

  trees |> Set.iter (fun (x, y) -> 
    trees 
    |> Set.filter (fun (x2, y2) -> y2 = y && x2 > x)
    |> Set.iter (fun (x2, y2) ->
      let length = x2 - x
      let y3 = y + length
      
      if isSquare trees (x, y) (x2, y2) (x2, y3) (x, y3) then
        count <- count + 1
    ))
  string count

let part2 (input: string) =
  let mutable trees = parseTrees input
  let points = Set.toArray trees

  let mutable count = 0

  for i in 0 .. points.Length - 1 do
    let (x, y) = points[i]

    for j in i + 1 .. points.Length - 1 do      
      let (x2, y2) = points[j]

      let xDiff = x2 - x
      let yDiff = y2 - y

      let (x3, y3) = (x2 - yDiff, y2 + xDiff)
      let (x4, y4) = (x3 - xDiff, y3 - yDiff)

      if (x3, y3) > (x, y) && (x4, y4) > (x, y) && isSquare trees (x, y) (x2, y2) (x3, y3) (x4, y4) then
        count <- count + 1
      
    trees <- Set.remove (x, y) trees
  string count
