@react.component
let make = () => {
    <div className="toolbar">
        <div className="undo-redo">
            <button className="undo-button">
                <Icons.UndoIcon/>
            </button>

            <button className="redo-button">
                <Icons.RedoIcon/>
            </button>
        </div>

        <div className="sheet-dimensions">
            <button className="dimensions-dropdown">
                {React.string("26 x 100")}
                <Icons.ChevronDownIcon/>
            </button>
        </div>
    </div>
}