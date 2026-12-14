@react.component
let make = (
    ~value: string,
    ~isSelected: bool,
    ~isEditing: bool,
    ~onStartEdit: unit => unit,
    ~onStopEdit: unit => unit,
    ~onEdit: string => unit,
    ~onCancelEdit: unit => unit,
    ~isReferenced: bool,
    ~isInRange: bool,
    ~onMouseDown: ReactEvent.Mouse.t => unit,
    ~onMouseEnter: unit => unit,
) => {
    let className =
    "spreadsheet-cell" ++
    (isSelected ? " selected" : "") ++
    (isInRange ? " in-range" : "") ++
    (isReferenced ? " referenced" : "")

    <div
        className={className}
        onMouseDown={event => if !isEditing { onMouseDown(event) }}
        onMouseEnter={_ => onMouseEnter()}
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
                    | "Enter" | "Tab" => onStopEdit()
                    | "Escape" => onCancelEdit()
                    | _ => ReactEvent.Keyboard.stopPropagation(event)
                    }}
            />
        } else {
            React.string(value)
        }}
    </div>
}