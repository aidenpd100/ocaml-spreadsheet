/* Render an individual spreadsheet cell and handle its editing interactions */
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
    let className = /* Dynamic css classes*/
        "spreadsheet-cell" ++
        (isSelected ? " selected" : "") ++
        (isInRange ? " in-range" : "") ++
        (isReferenced ? " referenced" : "")

    <div
        className={className}
        onMouseDown={event =>
            if !isEditing {
                onMouseDown(event) /* Handles mouse events when mouse is clicked. The grid handles the specific output for the event */
            }
        }
        onMouseEnter={_ => onMouseEnter()}
        onDoubleClick={_ =>
            if !isEditing {
                onStartEdit()
            }
        }
    >
        {if isEditing { /* Conditional rendering */
            <input
                className="cell-input"
                autoFocus=true
                value={value}
                onChange={event =>
                    onEdit(ReactEvent.Form.target(event)["value"])
                }
                onBlur={_ => onStopEdit()}
                onKeyDown={event => 
                    switch ReactEvent.Keyboard.key(event) {
                    | "Enter" | "Tab" =>
                        ReactEvent.Keyboard.preventDefault(event)
                        onStopEdit()

                    | "Escape" =>
                        ReactEvent.Keyboard.preventDefault(event)
                        ReactEvent.Keyboard.stopPropagation(event)
                        onCancelEdit()

                    | "ArrowUp" | "ArrowDown" | "ArrowLeft" | "ArrowRight" =>
                        // Keep arrow keys inside the input when editing a formula.
                        // Otherwise, allow the grid to commit the edit and move selection.
                        if String.startsWith(value, "=") {
                            ReactEvent.Keyboard.stopPropagation(event)
                        }

                    | _ =>
                        ReactEvent.Keyboard.stopPropagation(event)
                    }
                }
            />
        } else {
            React.string(value)
        }}
    </div>
}