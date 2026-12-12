@react.component
let make = () => {
    let (selectedCell, setSelectedCell) = React.useState(
        () => Coord.create(0, 0)
    )

    let (numRows, setNumRows) = React.useState(() => 26)
    let (numCols, setNumCols) = React.useState(() => 26)

    let handleSelectCell = (coord: Coord.t) => {
        setSelectedCell(_ => coord)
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

    <div className="spreadsheet">
        <Header />
        <ToolBar
            numRows={numRows}
            numCols={numCols}
            onResize={handleResize}
        />
        <FormulaBar selectedCell={selectedCell} />
        <Grid
            selectedCell={selectedCell}
            onSelectCell={handleSelectCell}
            numRows={numRows}
            numCols={numCols}
        />
    </div>
}