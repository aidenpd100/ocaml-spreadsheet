type t = {
    row: int,
    col: int,
}

let create = (row: int, col: int): t => {
    {row: row, col: col}
}

// Convert a coordinate to an A1-style cell reference
let toA1 = (coord: t): string => {
    let column = String.fromCharCode(65 + coord.col)
    let row = Int.toString(coord.row + 1)

    column ++ row
}