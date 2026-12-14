@react.component
let make = (~selectedCell: Coord.t) => {
    <div className="formula-bar">
        <div className="cell-reference">
            {React.string(Coord.toA1(selectedCell))}
        </div>

        <input className="formula-input" type_="text" placeholder="Enter a formula"/>
    </div>

}