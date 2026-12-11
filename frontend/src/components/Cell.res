@react.component
let make = (~value: string) => {
    <div className="spreadsheet-cell">
        {React.string(value)}
    </div>
}