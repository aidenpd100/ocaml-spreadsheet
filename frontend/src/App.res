@react.component
let make = () => {
  <div className="app">
    <h1> {React.string("CamlSheet")} </h1>
    <Spreadsheet />
  </div>
}