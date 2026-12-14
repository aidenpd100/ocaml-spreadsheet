@react.component
let make = () => {
    let (selectedCell, setSelectedCell) = React.useState(
        () => Coord.create(0, 0)
    )

    let (numRows, setNumRows) = React.useState(() => 26)
    let (numCols, setNumCols) = React.useState(() => 26)
    let (isEditing, setIsEditing) = React.useState(() => false)
    let (selectionEnd, setSelectionEnd) = React.useState(() => Coord.create(0, 0))

    let handleSelectCell = (coord: Coord.t) => {
        setSelectedCell(_ => coord)
        setSelectionEnd(_ => coord)
        setIsEditing(_ => false)
    }

    // move only the far corner of the selection
    let handleExtendSelection = (coord: Coord.t) => {
        setSelectionEnd(_ => coord)
    }

    let handleResize = (rows: int, cols: int) => {
        setNumRows(_ => rows)
        setNumCols(_ => cols)

        setSelectedCell(previous =>
            Coord.create(
                min(previous.row, rows - 1),
                min(previous.col, cols - 1)
            )
        )

        setSelectionEnd(previous =>
            Coord.create(
                min(previous.row, rows - 1),
                min(previous.col, cols - 1)
            )
        )
    }

    let (cells, setCells) = React.useState(() => Belt.Map.String.empty)

    let (textBeforeEdit, setTextBeforeEdit) = React.useState(() => "")

    // raw text of the selected cell ("" if it's empty)
    let selectedText =
        cells->Belt.Map.String.get(Coord.toA1(selectedCell))->Option.getOr("")
    
    // cells the selected formula reads, highlighted in green
    let referenced = Refs.referencedCells(selectedText)

    // replace the selected cell's text
    let handleEdit = (text: string) => {
        setCells(previous => previous->Belt.Map.String.set(Coord.toA1(selectedCell), text))
    }

    // remember the cell's text when an edit starts, so Escape can undo it
    let startEdit = () => {
        setTextBeforeEdit(_ => selectedText)
        setIsEditing(_ => true)
    }

    // Escape: put the old text back and stop editing
    let cancelEdit = () => {
        handleEdit(textBeforeEdit)
        setIsEditing(_ => false)
    }

    <div className="spreadsheet">
        <Header />
        <ToolBar
            numRows={numRows}
            numCols={numCols}
            onResize={handleResize}
        />
        <FormulaBar selectedCell={selectedCell} value={selectedText} onEdit={handleEdit} />
        <Grid
            selectedCell={selectedCell}
            onSelectCell={handleSelectCell}
            referenced={referenced}
            numRows={numRows}
            numCols={numCols}
            cellTexts={cells}
            isEditing={isEditing}
            onStartEdit={startEdit}
            onCancelEdit={cancelEdit}
            onStopEdit={() => setIsEditing(_ => false)}
            onEdit={handleEdit}
            selectionEnd={selectionEnd}
            onExtendSelection={handleExtendSelection}
        />
    </div>
}

