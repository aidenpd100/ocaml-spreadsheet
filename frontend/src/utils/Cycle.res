// Finds the arrows to draw for reference cycles.
// An arrow goes from a cell to a cell that reads it, but only when both are
// on the same loop: a cell that just reads a cycle also shows #CYCLE!,
// but it isn't part of the loop, so it gets no arrow.

let cycleError = "#CYCLE!"

// every (from, to, loop) where "to" reads "from", both are on a loop,
// and loop is every cell on that loop (used to bend the arrows outward)
let arrows = (
    cellTexts: Belt.Map.String.t<string>,
    cellValues: Belt.Map.String.t<string>,
): array<(string, string, array<string>)> => {
    // the cells currently showing #CYCLE!
    let inCycle =
        cellValues
        ->Belt.Map.String.keep((_, value) => value == cycleError)
        ->Belt.Map.String.keysToArray

    // the #CYCLE! cells that a cell's formula reads
    let reads = (coord: string) =>
        cellTexts
        ->Belt.Map.String.get(coord)
        ->Option.getOr("")
        ->Refs.referencedCells
        ->Array.filter(other => Array.includes(inCycle, other))

    // can we get from start to goal by following reads?
    // visited stops us from going around a loop forever
    let rec reaches = (start: string, goal: string, visited: array<string>): bool =>
        start == goal ||
        (!Array.includes(visited, start) &&
            reads(start)->Array.some(next => reaches(next, goal, Array.concat(visited, [start]))))

    // the cells on the same loop as cell: it can reach them and they can reach it
    let loopOf = (cell: string) =>
        inCycle->Array.filter(other => reaches(cell, other, []) && reaches(other, cell, []))

    // reader reads read; it's a loop if read leads back to reader
    inCycle->Array.flatMap(reader =>
        reads(reader)
        ->Array.filter(read => read != reader && reaches(read, reader, []))
        ->Array.map(read => (read, reader, loopOf(reader)))
    )
}
