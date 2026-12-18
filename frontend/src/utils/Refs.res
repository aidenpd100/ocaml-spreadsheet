// Finds the cells a formula reads, so the grid can highlight them.
// This is a simple text scan for the frontend only:
// the real parsing happens in OCaml on the server.

// "B3" -> Some({row: 2, col: 1}), or None if it isn't a valid reference
let fromA1 = (ref: string): option<Coord.t> => {
    let upper = String.toUpperCase(ref)
    let firstDigit = String.search(upper, %re("/[0-9]/"))

    if firstDigit <= 0 {
        None // -1 means no digits, 0 means no letters
    } else {
        let letters = String.slice(upper, ~start=0, ~end=firstDigit)
        let digits = String.slice(upper, ~start=firstDigit)

        // same math as letters_to_col_num in coord.ml: A = 1 ... Z = 26
        let col = letters->String.split("")->Array.reduce(0, (acc, letter) =>
            acc * 26 + (letter->String.charCodeAt(0)->Option.getOr(0) - 64)
        )

        switch Int.fromString(digits) {
        | Some(row) if row > 0 && !String.startsWith(digits, "0") =>
            Some(Coord.create(row - 1, col - 1))
        | _ => None
        }
    }
}

// every cell in the rectangle between two corners, in either order
let range = (a: Coord.t, b: Coord.t): array<Coord.t> => {
    let lowRow = min(a.row, b.row)
    let lowCol = min(a.col, b.col)
    let rows = Array.fromInitializer(~length=max(a.row, b.row) - lowRow + 1, i => lowRow + i)
    let cols = Array.fromInitializer(~length=max(a.col, b.col) - lowCol + 1, i => lowCol + i)

    rows->Array.flatMap(row => cols->Array.map(col => Coord.create(row, col)))
}

// "=SUM(A1:A2)*B1" -> ["A1", "A2", "B1"]; text that isn't a formula -> []
let referencedCells = (text: string): array<string> =>
    if !String.startsWith(text, "=") {
        []
    } else {
        switch String.match(text, %re("/[A-Za-z]+[0-9]+(:[A-Za-z]+[0-9]+)?/g")) {
        | None => []
        | Some(found) =>
            found
            ->Array.keepSome
            ->Array.flatMap(ref =>
                switch String.split(ref, ":") {
                | [a, b] =>
                    switch (fromA1(a), fromA1(b)) {
                    | (Some(a), Some(b)) => range(a, b)
                    | _ => []
                    }
                | _ => fromA1(ref)->Option.mapOr([], c => [c])
                }
            )
            ->Array.map(Coord.toA1)
        }
    }