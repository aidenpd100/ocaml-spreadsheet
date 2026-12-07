@react.component
let make = () => {
  <div className="spreadsheet">
    <table>
      <thead>
        <tr>
          <th />
          <th> {React.string("A")} </th>
          <th> {React.string("B")} </th>
          <th> {React.string("C")} </th>
        </tr>
      </thead>
      <tbody>
        <tr>
          <th> {React.string("1")} </th>
          <td />
          <td />
          <td />
        </tr>
        <tr>
          <th> {React.string("2")} </th>
          <td />
          <td />
          <td />
        </tr>
        <tr>
          <th> {React.string("3")} </th>
          <td />
          <td />
          <td />
        </tr>
      </tbody>
    </table>
  </div>
}