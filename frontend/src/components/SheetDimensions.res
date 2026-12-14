@react.component
let make = (
    ~numRows: int,
    ~numCols: int,
    ~onApply: (int, int) => unit,
    ~onCancel: unit => unit,
) => {
    let (draftRows, setDraftRows) = React.useState(
        () => Int.toString(numRows)
    )

    let (draftCols, setDraftCols) = React.useState(
        () => Int.toString(numCols)
    )

    let handleApply = () => {
        switch (Int.fromString(draftRows), Int.fromString(draftCols)) {
        | (Some(rows), Some(cols)) if rows > 0 && cols > 0 =>
            onApply(rows, cols)
        | _ => ()
        }
    }

    <div className="dimensions-popover">
        <h3>{React.string("Sheet Dimensions")}</h3>

        <div className="dimension-field">
            <label>{React.string("Columns")}</label>
            <input
                type_="number"
                min="1"
                value={draftCols}
                onChange={event => {
                    let value = ReactEvent.Form.target(event)["value"]
                    setDraftCols(_ => value)
                }}
            />
        </div>

        <div className="dimension-field">
            <label>{React.string("Rows")}</label>
            <input
                type_="number"
                min="1"
                value={draftRows}
                onChange={event => {
                    let value = ReactEvent.Form.target(event)["value"]
                    setDraftRows(_ => value)
                }}
            />
        </div>

        <div className="dimensions-actions">
            <button
                className="cancel-button"
                onClick={_ => onCancel()}
            >
                {React.string("Cancel")}
            </button>

            <button
                className="apply-button"
                onClick={_ => handleApply()}
            >
                {React.string("Apply")}
            </button>
        </div>
    </div>
}