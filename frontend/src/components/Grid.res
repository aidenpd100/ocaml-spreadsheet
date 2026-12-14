@react.component
@react.component
let make = (
    ~selectedCell: Coord.t,
    ~onSelectCell: Coord.t => unit,
    ~numRows: int,
    ~numCols: int,
    ~cellTexts: Belt.Map.String.t<string>,
) => {

    let columnLabels = Array.fromInitializer(~length=numCols,
        index => Coord.columnToLabel(index)
    )

    let columnHeaders = Array.mapWithIndex(columnLabels, (label, colIndex) => {
        let className = if colIndex == selectedCell.col {
            "column-header selected"
        } else {
            "column-header"
        }

        <div className={className} key={label}>
            {React.string(label)}
        </div>
    })

    let values = Array.fromInitializer(~length=numRows, _ => {
        Array.fromInitializer(~length=numCols, _ => "")
    })

    let rows = Array.mapWithIndex(values, (row, rowIndex) => {
        let cells = Array.mapWithIndex(row, (_value, colIndex) => {
            let coord = Coord.create(rowIndex, colIndex)
            let isSelected = coord == selectedCell
            let text = cellTexts->Belt.Map.String.get(Coord.toA1(coord))->Option.getOr("")

            <Cell
                key={Int.toString(colIndex)}
                value={text}
                isSelected={isSelected}
                onSelect={() => onSelectCell(coord)}
            />
        })

        let rowHeaderClass = if rowIndex == selectedCell.row {
            "row-header selected"
        } else {
            "row-header"
        }

        <div className="spreadsheet-row" key={Int.toString(rowIndex)}>
            <div className={rowHeaderClass}>
                {React.int(rowIndex + 1)}
            </div>

            {React.array(cells)}
        </div>
    })

    let handleKeyDown = event => {
        let key = ReactEvent.Keyboard.key(event)

        let offset = switch key {
        | "ArrowUp" => Some((-1, 0))
        | "ArrowDown" | "Enter" => Some((1, 0))
        | "ArrowLeft" => Some((0, -1))
        | "ArrowRight" | "Tab" => Some((0, 1))
        | _ => None
        }

        switch offset {
        | Some((rowOffset, colOffset)) =>
            ReactEvent.Keyboard.preventDefault(event)

            let newCoord = Coord.move(
                selectedCell,
                rowOffset,
                colOffset,
                numRows,
                numCols
            )

            onSelectCell(newCoord)

        | None => ()
        }
    }

    <div className="spreadsheet-grid" tabIndex={0} onKeyDown={handleKeyDown}>
        <div className="column-headers">
            <div className="corner-header" />
            {React.array(columnHeaders)}
        </div>

        {React.array(rows)}
    </div>
}