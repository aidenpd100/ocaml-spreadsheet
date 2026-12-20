/* Display the selected cell reference and allow the user to edit a cells raw content */
@react.component
let make = (
    ~selectedCell: Coord.t, /* Props */
    ~value: string,
    ~onEdit: string => unit,
    ~onCommit: unit => unit,
    ~onCancel: unit => unit,
) => {
    <div className="formula-bar">
        <div className="cell-reference">
            {React.string(Coord.toA1(selectedCell))} /* Convert the coord into A1 style and displays it */
        </div>

        <input
            className="formula-input"
            type_="text"
            placeholder="Enter a formula"
            value={value}
            onChange={event =>
                onEdit(ReactEvent.Form.target(event)["value"]) /* extracts the new value and passes it to the parent through onEdit */
            }
            onBlur={_ => onCommit()}
            onKeyDown={event =>
                switch ReactEvent.Keyboard.key(event) {
                | "Enter" =>
                    ReactEvent.Keyboard.preventDefault(event)
                    onCommit()
                | "Escape" =>
                    ReactEvent.Keyboard.preventDefault(event)
                    onCancel()
                | _ => ()
                }
            }
        />
    </div>
}