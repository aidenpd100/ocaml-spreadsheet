@react.component
let make = (~selectedCell: Coord.t, ~value: string, ~onEdit: string => unit) => {
    <div className="formula-bar">
        <div className="cell-reference">
            {React.string(Coord.toA1(selectedCell))}
        </div>

        <input
            className="formula-input"
            type_="text"
            placeholder="Enter a formula"
            value={value}
            onChange={event => onEdit(ReactEvent.Form.target(event)["value"])}
        />
    </div>
}