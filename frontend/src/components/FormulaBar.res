@react.component
let make = () => {
    <div className="formula-bar">
        <div className="cell-reference">
            {React.string("A1")}
        </div>

        <input className="formula-input" type_="text" placeholder="Enter a formula"/>
    </div>

}