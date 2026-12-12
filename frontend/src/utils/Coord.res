type t = {
    row: int,
    col: int,
}

let create = (row: int, col: int): t => {
    {row: row, col: col}
}

// Converts a zero-based column index to a spreadsheet column label
let rec columnToLabel = (col: int): string => {
    let letter = String.fromCharCode(65 + mod(col, 26))

    if col < 26 {
        letter
    } else {
        columnToLabel(col / 26 - 1) ++ letter
    }
}

// Convert a coordinate to an A1-style cell reference
let toA1 = (coord: t): string => {
    let column = columnToLabel(coord.col)
    let row = Int.toString(coord.row + 1)
    column ++ row
}

// Moves a coordinate while keeping it within the grid boundaries
let move = (
    coord: t,
    rowOffset: int,
    colOffset: int,
    numRows: int,
    numCols: int,
): t => {
    let row = max(0, min(coord.row + rowOffset, numRows - 1))
    let col = max(0, min(coord.col + colOffset, numCols - 1))

    create(row, col)
}