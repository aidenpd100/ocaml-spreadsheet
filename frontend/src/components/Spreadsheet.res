@react.component
let make = () => {
    let (selectedCell, setSelectedCell) = React.useState(
        () => Coord.create(0, 0)
    )

    let (numRows, setNumRows) = React.useState(() => 26)
    let (numCols, setNumCols) = React.useState(() => 26)
    let (isEditing, setIsEditing) = React.useState(() => false)

    let handleSelectCell = (coord: Coord.t) => {
        setSelectedCell(_ => coord)
        setIsEditing(_ => false)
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
    }

    let (cells, setCells) = React.useState(() => Belt.Map.String.empty)

    // raw text of the selected cell ("" if it's empty)
    let selectedText =
        cells->Belt.Map.String.get(Coord.toA1(selectedCell))->Option.getOr("")
    
    // cells the selected formula reads, highlighted in green
    let referenced = Refs.referencedCells(selectedText)

    // replace the selected cell's text
    let handleEdit = (text: string) => {
        setCells(previous => previous->Belt.Map.String.set(Coord.toA1(selectedCell), text))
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
            onStartEdit={() => setIsEditing(_ => true)}
            onStopEdit={() => setIsEditing(_ => false)}
            onEdit={handleEdit}
        />
    </div>
}

