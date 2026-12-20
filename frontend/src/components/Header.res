@react.component
let make = (
    ~onSave: unit => unit, /* These are labeled arguments that represent callback functions by the parent component */
    ~onLoad: unit => unit, /* Header notifies the parent function when the button is clicked */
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