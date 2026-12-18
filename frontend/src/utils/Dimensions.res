let maxRows = 500
let maxCols = 100
let maxCells = 10000

let validate = (rows: int, cols: int) : result<unit, string> => {
    if rows < 1 {
        Error("Rows must be at least 1")
    } else if cols < 1 {
        Error("Columns must be at least 1")
    } else if rows > maxRows {
        Error("Rows cannot exceed 500")
    } else if cols > maxCols {
        Error("Columns cannot exceed 100")
    } else if (rows * cols) > maxCells {
        Error("Sheet cannot exceed 10,000 cells")
    } else {
        Ok ()
    }
}

// Convert a string to an integer only if it contains a whole number
let parseDimension = (value: string): option<int> => {
    let pattern = %re("/^-?[0-9]+$/")

    if RegExp.test(pattern, value) {
        Int.fromString(value)
    } else {
        None
    }
}