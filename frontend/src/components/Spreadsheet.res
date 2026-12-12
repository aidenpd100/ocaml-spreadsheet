@react.component
let make = () => {
    // Initialize the selected cell to A1
    let (selectedCell, setSelectedCell) = React.useState(
        () => Coord.create(0, 0)
    )

    // Update the selected cell
    let handleSelectCell = (coord: Coord.t) => {
        setSelectedCell(_ => coord)
    }

    <div className="spreadsheet">
        <Header />
        <ToolBar />
        <FormulaBar selectedCell={selectedCell} />
        <Grid
            selectedCell={selectedCell}
            onSelectCell={handleSelectCell}
        />
    </div>
}