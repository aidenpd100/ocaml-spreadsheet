/* Allows users to propose new dimensions, validates them, and either apply or discard the changes */
@react.component
let make = (
    ~numRows: int,
    ~numCols: int,
    ~onApply: (int, int) => unit,
    ~onCancel: unit => unit,
) => {
    /*Draft state is used because we only want the dimensions to change when the user clicks apply */
    /* Draft state for proposed num rows */
    let (draftRows, setDraftRows) = React.useState(
        () => Int.toString(numRows)
    )

    /* Draft state for proposed num cols */
    let (draftCols, setDraftCols) = React.useState(
        () => Int.toString(numCols)
    )

    /*Attempts to parse the strings into integers */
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
        /* patterm match in integers for row/col and check validation */
        switch (
            Dimensions.parseDimension(draftRows),
            Dimensions.parseDimension(draftCols),
            validation
        ) {
        | (Some(rows), Some(cols), Ok()) => 
            onApply(rows, cols) /* call when everything succeeds */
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
                    /* Retrieves the element associated with the form event
                     then access the elements current value
                     and then updates the draft column state with the new string
                     react then recalulates the validation
                     */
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