@send external focus: Dom.element => unit = "focus"

@react.component
let make = (
    ~cellValues: Belt.Map.String.t<string>, /*Immutable maps with string keys and string values */
    ~selectedCell: Coord.t,
    ~onSelectCell: Coord.t => unit,
    ~numRows: int,
    ~numCols: int,
    ~cellTexts: Belt.Map.String.t<string>,
    ~draftText: string,
    ~isEditing: bool,
    ~onStartEdit: string => unit,
    ~onStopEdit: unit => unit,
    ~onEdit: string => unit,
    ~onClearCell: unit => unit,
    ~referenced: array<string>,
    ~onCancelEdit: unit => unit,
    ~selectionEnd: Coord.t,
    ~onExtendSelection: Coord.t => unit,
    ~isFormulaEditing: bool,
    ~onStartFormulaDrag: Coord.t => unit,
    ~onExtendFormulaDrag: Coord.t => unit,
    ~onStopFormulaDrag: unit => unit,
) => {

    // Determine the boundaries of the selected rectangle
    let minRow = min(selectedCell.row, selectionEnd.row)
    let maxRow = max(selectedCell.row, selectionEnd.row)
    let minCol = min(selectedCell.col, selectionEnd.col)
    let maxCol = max(selectedCell.col, selectionEnd.col)

    // Track whether the user is dragging across cells
    let (isDragging, setIsDragging) = React.useState(() => false)

    let columnLabels = Array.fromInitializer(
        ~length=numCols,
        index => Coord.columnToLabel(index)
    )

    // Generate column headers 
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

            // Original cell contents
            let raw = cellTexts
                ->Belt.Map.String.get(Coord.toA1(coord))
                ->Option.getOr("")

            // Evaluated value returned by the backend
            let evaluated = cellValues
                ->Belt.Map.String.get(Coord.toA1(coord))
                ->Option.getOr(raw)

            <Cell
                key={Int.toString(colIndex)}
                value={isSelected && isEditing ? draftText : evaluated}
                isSelected={isSelected}
                isInRange={
                    rowIndex >= minRow &&
                    rowIndex <= maxRow &&
                    colIndex >= minCol &&
                    colIndex <= maxCol
                }
                isReferenced={Array.includes(referenced, Coord.toA1(coord))}
                isEditing={isSelected && isEditing}
                onMouseDown={event => {
                    if isFormulaEditing {
                        // Prevent the formula input from losing focus
                        ReactEvent.Mouse.preventDefault(event)

                        onStartFormulaDrag(coord)
                    } else {
                        onStopEdit()

                        if ReactEvent.Mouse.shiftKey(event) {
                            onExtendSelection(coord)
                        } else {
                            onSelectCell(coord)
                            setIsDragging(_ => true)
                        }
                    }
                }}
                onMouseEnter={() =>
                    if isFormulaEditing {
                        // Extend the reference only when a formula drag is active
                        onExtendFormulaDrag(coord)
                    } else if isDragging {
                        onExtendSelection(coord)
                    }
                }
                onStartEdit={() => onStartEdit(raw)}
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

    // Return focus to the grid when editing stops
    React.useEffect1(() => {
        if !isEditing {
            switch gridRef.current->Nullable.toOption {
            | Some(element) => element->focus
            | None => ()
            }
        }
        None
    }, [isEditing])

    // Handle keyboard navigation and cell editing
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

                // Typing starts a new draft and replaces the old contents
                onStartEdit(key)

            } else if key == "Backspace" || key == "Delete" {
                ReactEvent.Keyboard.preventDefault(event)

                // Clear the selected cell through the backend
                onClearCell()
            }
        }
    }

    <div
        className="spreadsheet-grid"
        tabIndex={0}
        onKeyDown={handleKeyDown}
        onMouseUp={_ => {
            setIsDragging(_ => false)
            onStopFormulaDrag()
        }}
        onMouseLeave={_ => {
            setIsDragging(_ => false)
            onStopFormulaDrag()
        }}
        ref={ReactDOM.Ref.domRef(gridRef)}
    >
        <div className="column-headers">
            <div className="corner-header" />
            {React.array(columnHeaders)}
        </div>

        {React.array(rows)}

        <CycleArrow cellTexts={cellTexts} cellValues={cellValues} numRows={numRows} numCols={numCols} />
    </div>
}