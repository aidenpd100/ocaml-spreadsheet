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

    let validation = switch (
        Dimensions.parseDimension(draftRows),
        Dimensions.parseDimension(draftCols)
    ) {
    | (Some(rows), Some(cols)) =>
        Dimensions.validate(rows, cols)
    | _ =>
        Error("Rows and columns must be valid whole numbers")
    }

    let isValid = 
        switch validation {
            | Ok () => true
            | Error (_) => false
        
    // Return true if validation succeeded
    // Return false if validation failed
    }

    let handleApply = () => {
        switch (
            Dimensions.parseDimension(draftRows),
            Dimensions.parseDimension(draftCols),
            validation
        ) {
        | (Some(rows), Some(cols), Ok()) => 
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

        {switch validation {
        | Ok() => React.null
        | Error(message) =>
            <p className="dimension-error">
                {React.string(message)}
            </p>
        }}

        <div className="dimensions-actions">
            <button
                className="cancel-button"
                onClick={_ => onCancel()}
            >
                {React.string("Cancel")}
            </button>

            <button 
                disabled={!isValid}
                className="apply-button"
                onClick={_ => handleApply()}
            >
                {React.string("Apply")}
            </button>
        </div>
    </div>
}