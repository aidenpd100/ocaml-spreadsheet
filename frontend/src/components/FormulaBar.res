@react.component
let make = (
    ~selectedCell: Coord.t,
    ~value: string,
    ~onEdit: string => unit,
    ~onCommit: unit => unit,
    ~onCancel: unit => unit,
) => {
    <div className="formula-bar">
        <div className="cell-reference">
            {React.string(Coord.toA1(selectedCell))}
        </div>

        <input
            className="formula-input"
            type_="text"
            placeholder="Enter a formula"
            value={value}
            onChange={event =>
                onEdit(ReactEvent.Form.target(event)["value"])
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