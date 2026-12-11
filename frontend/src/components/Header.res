@react.component
let make = () => {
    <header className="app-header">
        <h1>{React.string("CamlSheet")}</h1>

        <div className="header-actions">
            <button className="load-button">
                {React.string("Load")}
            </button>

            <button className="save-button">
                {React.string("Save")}
            </button>
        </div>
    </header>
}