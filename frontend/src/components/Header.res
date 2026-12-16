@react.component
let make = (
    ~onSave: unit => unit,
    ~onLoad: unit => unit,
) => {
    <header className="app-header">
        <h1>{React.string("CamlSheet")}</h1>

        <div className="header-actions">
            <button
                className="load-button"
                onClick={_ => onLoad()}
            >
                {React.string("Load")}
            </button>

            <button
                className="save-button"
                onClick={_ => onSave()}
            >
                {React.string("Save")}
            </button>
        </div>
    </header>
}