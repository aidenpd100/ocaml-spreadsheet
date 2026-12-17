@react.component
let make = (
    ~numRows: int,
    ~numCols: int,
    ~onResize: (int, int) => unit,
    ~onUndo: unit => unit,
    ~onRedo: unit => unit,
    ~canUndo: bool,
    ~canRedo: bool,
) => {
    let (isOpen, setIsOpen) = React.useState(() => false)

    let handleApply = (rows, cols) => {
        onResize(rows, cols)
        setIsOpen(_ => false)
    }

    <div className="toolbar">
        <div className="undo-redo">
            <button
                className="undo-button"
                onClick={_ => onUndo()}
                disabled={!canUndo}
                title="Undo"
            >
                <Icons.UndoIcon />
            </button>

            <button
                className="redo-button"
                onClick={_ => onRedo()}
                disabled={!canRedo}
                title="Redo"
            >
                <Icons.RedoIcon />
            </button>
        </div>

        <div className="sheet-dimensions">
            <button
                className="dimensions-dropdown"
                onClick={_ => setIsOpen(previous => !previous)}
            >
                {React.string(
                    Int.toString(numCols) ++ " × " ++ Int.toString(numRows)
                )}
                <Icons.ChevronDownIcon />
            </button>

            {if isOpen {
                <SheetDimensions
                    numRows={numRows}
                    numCols={numCols}
                    onApply={handleApply}
                    onCancel={() => setIsOpen(_ => false)}
                />
            } else {
                React.null
            }}
        </div>
    </div>
}