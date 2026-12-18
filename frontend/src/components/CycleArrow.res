// Draws a red arrow for every reference in a cycle, on top of the grid.
// These sizes must match global.css: cells are 100 x 28,
// row headers are 40 wide, and column headers are 28 tall.
let cellWidth = 100.
let cellHeight = 28.
let rowHeaderWidth = 40.
let columnHeaderHeight = 28.

// the center of a cell, in pixels from the top left corner of the grid
let center = (a1: string): option<(float, float)> =>
    Refs.fromA1(a1)->Option.map(c => (
        rowHeaderWidth +. Int.toFloat(c.col) *. cellWidth +. cellWidth /. 2.,
        columnHeaderHeight +. Int.toFloat(c.row) *. cellHeight +. cellHeight /. 2.,
    ))

// the middle of the cell side that faces direction (ox, oy): left, right, top or bottom.
// Distances are compared in half-cells, since cells are wider than they are tall
let edge = ((x, y), (ox, oy)) => {
    let halfWidth = cellWidth /. 2.
    let halfHeight = cellHeight /. 2.
    if Math.abs(ox) /. halfWidth > Math.abs(oy) /. halfHeight {
        (ox > 0. ? x +. halfWidth : x -. halfWidth, y) // left or right side
    } else {
        (x, oy > 0. ? y +. halfHeight : y -. halfHeight) // top or bottom side
    }
}

// an SVG path that curves from the side of one cell to the side of another.
// (gx, gy) is the middle of the loop: curves bend away from it, so a loop
// draws as a ring instead of arrows crossing each other
let curve = ((x1, y1), (x2, y2), (gx, gy)) => {
    let (dx, dy) = (x2 -. x1, y2 -. y1)
    let length = Math.sqrt(dx *. dx +. dy *. dy)
    let bend = 60.
    let (mx, my) = ((x1 +. x2) /. 2., (y1 +. y2) /. 2.)
    // the bend: bend pixels sideways from the straight line between the cells
    let (ox, oy) = (-. dy /. length *. bend, dx /. length *. bend)
    // point it away from the middle of the loop. When the middle is on the line
    // (two cells reading each other), keep it, so A -> B and B -> A bend opposite ways
    let away = (mx -. gx) *. ox +. (my -. gy) *. oy
    let (ox, oy) = away < -1. ? (-. ox, -. oy) : (ox, oy)
    // if that bends off the left or top of the grid (under the headers), bend the other way
    let (ox, oy) =
        mx +. ox < rowHeaderWidth || my +. oy < columnHeaderHeight ? (-. ox, -. oy) : (ox, oy)
    // both ends leave through the side of their cell that faces the bend
    let (sx, sy) = edge((x1, y1), (ox, oy))
    let (ex, ey) = edge((x2, y2), (ox, oy))
    let n = Float.toString
    `M ${n(sx)} ${n(sy)} Q ${n(mx +. ox)} ${n(my +. oy)} ${n(ex)} ${n(ey)}`
}

// the average position of some cells
let middle = (cells: array<string>): (float, float) => {
    let points = cells->Array.filterMap(center)
    let count = Int.toFloat(Array.length(points))
    let (sumX, sumY) = points->Array.reduce((0., 0.), ((sx, sy), (x, y)) => (sx +. x, sy +. y))
    (sumX /. count, sumY /. count)
}

@react.component
let make = (
    ~cellTexts: Belt.Map.String.t<string>,
    ~cellValues: Belt.Map.String.t<string>,
    ~numRows: int,
    ~numCols: int,
) => {
    let width = rowHeaderWidth +. Int.toFloat(numCols) *. cellWidth
    let height = columnHeaderHeight +. Int.toFloat(numRows) *. cellHeight

    let paths =
        Cycle.arrows(cellTexts, cellValues)->Array.filterMap(((from, to_, loop)) =>
            switch (center(from), center(to_)) {
            | (Some(a), Some(b)) =>
                Some(
                    <path
                        key={from ++ "->" ++ to_}
                        className="cycle-arrow"
                        d={curve(a, b, middle(loop))}
                        markerEnd="url(#cycle-arrowhead)"
                    />,
                )
            | _ => None
            }
        )

    <svg
        className="cycle-arrows"
        width={Float.toString(width)}
        height={Float.toString(height)}
    >
        <defs>
            <marker
                id="cycle-arrowhead"
                viewBox="0 0 10 10"
                refX="10"
                refY="5"
                markerWidth="7"
                markerHeight="7"
                orient="auto"
            >
                <path d="M 0 0 L 10 5 L 0 10 z" fill="#dc2626" />
            </marker>
        </defs>
        {React.array(paths)}
    </svg>
}