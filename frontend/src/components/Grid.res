@send external focus: Dom.element => unit = "focus"
@react.component
let make = (
    ~selectedCell: Coord.t,
    ~onSelectCell: Coord.t => unit,
    ~numRows: int,
    ~numCols: int,
    ~cellTexts: Belt.Map.String.t<string>,
    ~isEditing: bool,
    ~onStartEdit: unit => unit,
    ~onStopEdit: unit => unit,
    ~onEdit: string => unit,
    ~referenced: array<string>,
    ~onCancelEdit: unit => unit,
    ~selectionEnd: Coord.t,
    ~onExtendSelection: Coord.t => unit,
) => {

    // the selected rectangle, whichever way it was dragged
    let minRow = min(selectedCell.row, selectionEnd.row)
    let maxRow = max(selectedCell.row, selectionEnd.row)
    let minCol = min(selectedCell.col, selectionEnd.col)
    let maxCol = max(selectedCell.col, selectionEnd.col)

    // true while the mouse button is held down after clicking a cell
    let (isDragging, setIsDragging) = React.useState(() => false)

    let columnLabels = Array.fromInitializer(~length=numCols,
        index => Coord.columnToLabel(index)
    )

    let columnHeaders = Array.mapWithIndex(columnLabels, (label, colIndex) => {
        let className = if colIndex >= minCol && colIndex <= maxCol {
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
                isInRange={rowIndex >= minRow && rowIndex <= maxRow && colIndex >= minCol && colIndex <= maxCol}
                isReferenced={Array.includes(referenced, Coord.toA1(coord))}
                isEditing={isSelected && isEditing}
                onMouseDown={event =>
                    if ReactEvent.Mouse.shiftKey(event) {
                        onExtendSelection(coord) // shift+click: stretch the range to here
                    } else {
                        onSelectCell(coord)
                        setIsDragging(_ => true)
                    }}
                onMouseEnter={() =>
                    if isDragging {
                        onExtendSelection(coord) // dragging over a cell stretches the range
                    }}
                onStartEdit={onStartEdit}
                onStopEdit={onStopEdit}
                onCancelEdit={onCancelEdit}
                onEdit={onEdit}
            />
        })

        let rowHeaderClass = if rowIndex >= minRow && rowIndex <= maxRow {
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

    let gridRef = React.useRef(Nullable.null)

    // whenever editing stops (and on first load), focus the grid so arrow keys and typing work
    React.useEffect1(() => {
        if !isEditing {
            switch gridRef.current->Nullable.toOption {
            | Some(element) => element->focus
            | None => ()
            }
        }
        None
    }, [isEditing])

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

        | None =>
            let isPrintable =
                String.length(key) == 1 &&
                !ReactEvent.Keyboard.metaKey(event) &&
                !ReactEvent.Keyboard.ctrlKey(event)

            if isPrintable {
                ReactEvent.Keyboard.preventDefault(event)
                onEdit(key)       // typing replaces the old contents, like Excel
                onStartEdit()
            } else if key == "Backspace" || key == "Delete" {
                onEdit("")
            }
        }
    }

    <div
        className="spreadsheet-grid"
        tabIndex={0}
        onKeyDown={handleKeyDown}
        onMouseUp={_ => setIsDragging(_ => false)}
        onMouseLeave={_ => setIsDragging(_ => false)}
        ref={ReactDOM.Ref.domRef(gridRef)}
    >
        <div className="column-headers">
            <div className="corner-header" />
            {React.array(columnHeaders)}
        </div>

        {React.array(rows)}
    </div>
}