@react.component
let make = () => {
    let numRows = 20
    let numCols = 15

    let values = Array.fromInitializer(~length=numRows, _ => {
        Array.fromInitializer(~length=numCols, _ => "")
    })

    let rows = Array.map(values, row => {
        let cells = Array.map(row, value => <Cell value={value} />)

        <div className="spreadsheet-row">
            {React.array(cells)}
        </div>
    })

    <div className="spreadsheet-grid">
        {React.array(rows)}
    </div>
}