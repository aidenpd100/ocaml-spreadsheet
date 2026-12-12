@react.component
let make = (
    ~value: string,
    ~isSelected: bool,
    ~onSelect: unit => unit,
) => {
    let className = if isSelected {
        "spreadsheet-cell selected"
    } else {
        "spreadsheet-cell"
    }

    <div
        className={className}
        onClick={_ => onSelect()}
    >
        {React.string(value)}
    </div>
}