@react.component
let make = () => {
    let numRows = 26
    let numCols = 26

    let columnLabels = Array.fromInitializer(
        ~length=numCols,
        index => String.fromCharCode(65 + index)
    )

    let columnHeaders = Array.map(columnLabels, label =>
        <div className="column-header" key={label}>
            {React.string(label)}
        </div>
    )

    let values = Array.fromInitializer(~length=numRows, _ => {
        Array.fromInitializer(~length=numCols, _ => "")
    })

    let rows = Array.mapWithIndex(values, (row, rowIndex) => {
        let cells = Array.mapWithIndex(row, (value, colIndex) =>
            <Cell key={Int.toString(colIndex)} value={value} />
        )

        <div className="spreadsheet-row" key={Int.toString(rowIndex)}>
            <div className="row-header">
                {React.int(rowIndex + 1)}
            </div>

            {React.array(cells)}
        </div>
    })

    <div className="spreadsheet-grid">
        <div className="column-headers">
            <div className="corner-header" />
            {React.array(columnHeaders)}
        </div>

        {React.array(rows)}
    </div>
}