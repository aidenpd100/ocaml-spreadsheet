@react.component
let make = (
    ~value: string,
    ~isSelected: bool,
    ~isEditing: bool,
    ~onSelect: unit => unit,
    ~onStartEdit: unit => unit,
    ~onStopEdit: unit => unit,
    ~onEdit: string => unit,
) => {
    let className = if isSelected {
        "spreadsheet-cell selected"
    } else {
        "spreadsheet-cell"
    }

    <div
        className={className}
        onClick={_ => onSelect()}
        onDoubleClick={_ => onStartEdit()}
    >
        {if isEditing {
            <input
                className="cell-input"
                autoFocus=true
                value={value}
                onChange={event => onEdit(ReactEvent.Form.target(event)["value"])}
                onBlur={_ => onStopEdit()}
                onKeyDown={event =>
                    switch ReactEvent.Keyboard.key(event) {
                    | "Enter" | "Escape" | "Tab" => onStopEdit()
                    | _ => ReactEvent.Keyboard.stopPropagation(event)
                    }}
            />
        } else {
            React.string(value)
        }}
    </div>
}