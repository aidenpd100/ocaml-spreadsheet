type t = {
  coord: string,
  raw: string,
  value: string,
  kind: string,
}

/* Create an empty cell */
let empty = (coord: string): t => {
  coord,
  raw: "",
  value: "",
  kind: "empty",
}

/* Retrieve a string field from a JSON object */
let getString = (obj: dict<JSON.t>, key: string): option<string> => {
  switch Dict.get(obj, key) {
  | Some(data) => JSON.Decode.string(data)
  | None => None
  }
}

/* Decode a single cell 
 Checks if it is a json and then creates a tuple containing the results
 of retreiving each required field
 the object gets rejected if any field is missing
*/
let decode = (data: JSON.t): option<t> => {
  switch JSON.Decode.object(data) {
  | Some(obj) =>
    switch (
      getString(obj, "coord"),
      getString(obj, "raw"),
      getString(obj, "value"),
      getString(obj, "type"),
    ) {
    | (Some(coord), Some(raw), Some(value), Some(kind)) =>
      Some({coord, raw, value, kind})
    | _ => None
    }
  | None => None
  }
}

/* Decode an array of cells inside a response */
let decodeCells = (data: JSON.t, key: string): option<array<t>> => {
  switch JSON.Decode.object(data) {
  | Some(obj) =>
    switch Dict.get(obj, key) {
    | Some(value) =>
      switch JSON.Decode.array(value) {
      | Some(items) =>
        let decoded = Array.filterMap(items, decode)
        if Array.length(decoded) == Array.length(items) {
          Some(decoded)
        } else {
          None
        }
      | None => None
      }
    | None => None
    }
  | None => None
  }
}