/* Handles HTTP communication between the ReScript frontend
   and the OCaml Dream backend.

   Uses JavaScript's Fetch API through ReScript's Foreign
   Function Interface (FFI).

   Asynchronous requests use promises, while result types
   represent successful responses and errors.
*/

/* Abstract type representing a JavaScript HTTP response.
   Its internal implementation is provided by the browser. */
type response

/* HTTP request configuration.
   The body is optional because not every request sends data. */
type requestOptions = {
  method: string,
  headers: dict<string>,
  body?: string,
}

/* JavaScript Fetch API bindings.

   @val: Accesses a JavaScript value or function.
   @send: Calls a method on a JavaScript object.
   @get: Retrieves a property from a JavaScript object.

   These bindings allow us to access browser functionality
   through typed ReScript interfaces.
*/

/* Sends a GET request using JavaScript's fetch(url). */
@val
external fetch: string => promise<response> = "fetch"

/* Sends a configured request using fetch(url, options). */
@val
external fetchWithOptions: (string, requestOptions) => promise<response> = "fetch"

/* Reads and parses the response body asynchronously.
   Equivalent to response.json() in JavaScript. */
@send
external json: response => promise<JSON.t> = "json"

/* Checks whether the HTTP status is in the successful
   range of 200 through 299. */
@get
external isOk: response => bool = "ok"

/* Retrieves the numerical HTTP status code. */
@get
external status: response => int = "status"

/* Converts an HTTP response into a result type.
   Returns Ok(data) for successful responses and
   Error(data) for unsuccessful responses. */
let handleResponse = async (response: response) => {
  // Wait for the browser to read and parse the response body.
  let data = await json(response)

  // Fetch does not automatically reject HTTP error statuses,
  // so the response status must be checked explicitly.
  if isOk(response) {
    Ok(data)
  } else {
    Error(data)
  }
}

/* Reusable helper for GET requests.
   Handles asynchronous retrieval and network errors. */
let get = async (url: string) => {
    try {
        let response = await fetch(url)
        await handleResponse(response)
    } catch {
        // Convert exceptions into a consistent JSON error result.
        | _ => Error(JSON.Encode.string("Could not retrieve"))
    }
}

/* Reusable helper for POST and PUT requests.
   Accepts an optional JSON request body. */
let send = async (url: string, method: string, body: option<JSON.t>) => {
    try {
        // Configure the request to communicate using JSON.
        let headers = Dict.make()
        Dict.set(headers, "Content-Type", "application/json")

        // Construct request options based on whether a body
        // was provided.
        let options = switch body {
        | Some(data) => {
            method,
            headers,

            // Serialize the JSON value into a string before
            // transmitting it over HTTP.
            body: JSON.stringify(data),
            }
        | None => {
            method,
            headers,
            }
        }

        // Send the request asynchronously and process its response.
        let response = await fetchWithOptions(url, options)
        await handleResponse(response)

    } catch {
        | _ => Error(JSON.Encode.string("Could not send"))
    }
}

/* Converts a successful JSON response into an array of
   typed CellData records.

   The key identifies the property containing the cell array:
   - "cells" for retrieving a range.
   - "changed" for spreadsheet modifications.

   Existing HTTP errors are propagated without decoding.
*/
let decodeCellResponse = (response: result<JSON.t, JSON.t>, key: string) => {
  switch response {
  | Ok(data) =>
    switch CellData.decodeCells(data, key) {
    | Some(cells) => Ok(cells)
    | None => Error(JSON.Encode.string("Invalid cell response"))
    }
  | Error(error) => Error(error)
  }
}

/* Checks whether the backend server is responding.
   Backend handler: Routes.health_check.

   Returns the promise directly, so async and await
   are not necessary in this function. */
let healthCheck = () => {
  get("/api/health_check")
}

/* Retrieves an individual cell using its A1-style coordinate.
   Backend handler: Routes.get_cell. */
let getCell = async (coord: string) => {
  // Include the coordinate as a dynamic URL path parameter.
  let response = await get("/api/cells/" ++ coord)

  switch response {
  | Ok(data) =>
    // Validate and convert the JSON into a typed cell record.
    switch CellData.decode(data) {
    | Some(cell) => Ok(cell)
    | None => Error(JSON.Encode.string("Invalid cell response"))
    }
  | Error(error) => Error(error)
  }
}

/* Retrieves stored cells within a rectangular range.
   Backend handler: Routes.get_cells. */
let getCells = async (~from: string, ~to_: string) => {
  // Construct a URL containing the starting and ending
  // coordinates as query parameters.
  // The backend extracts these using Dream.query.
  let response = await get(
    "/api/cells?from=" ++ from ++ "&to=" ++ to_
  )

  // Decode the array stored under the backend's "cells" property.
  decodeCellResponse(response, "cells")
}

/* Updates an individual cell using its coordinate and raw input.
   Backend handler: Routes.update_cell. */
let updateCell = async (coord: string, raw: string) => {
  // Construct the JSON request body expected by Json.raw_of_json.
  // Example: {"raw": "=A1*2"}
  let body = JSON.Encode.object(
    Dict.fromArray([("raw", JSON.Encode.string(raw))])
  )

  // Send the coordinate in the URL and the raw input in the body.
  let response = await send(
    "/api/cells/" ++ coord,
    "PUT",
    Some(body),
  )

  // The backend evaluates the formula and recalculates
  // dependent cells. Decode all affected cells so the
  // frontend can update their displayed values.
  decodeCellResponse(response, "changed")
}

/* Retrieves undo and redo availability.
   Backend handler: Routes.get_history.

   Returns JSON containing the can_undo and can_redo booleans. */
let getHistory = () => {
  get("/api/history")
}

/* Requests the previous spreadsheet version.
   Backend handler: Routes.undo.

   No request body is needed because the backend maintains
   the spreadsheet's history. */
let undo = async () => {
  let response = await send("/api/undo", "POST", None)

  // Decode the cells affected by the undo operation.
  decodeCellResponse(response, "changed")
}

/* Requests the next spreadsheet version.
   Backend handler: Routes.redo. */
let redo = async () => {
  let response = await send("/api/redo", "POST", None)
  decodeCellResponse(response, "changed")
}

/* Retrieves the serialized spreadsheet for saving.
   Backend handler: Routes.save_sheet.

   Returns raw persistence JSON rather than decoded cell
   records. FileUtils handles creating the downloadable file. */
let saveSheet = () => {
  get("/api/save")
}

/* Sends uploaded spreadsheet data to the backend.
   Backend handler: Routes.load_sheet.

   The backend validates the data, reconstructs the spreadsheet,
   and returns all affected cells. */
let loadSheet = async (data: JSON.t) => {
  let response = await send("/api/load", "POST", Some(data))
  decodeCellResponse(response, "changed")
}

/* Extracts a readable error message from a JSON error value.

   Supports both frontend-generated JSON strings and
   backend-generated JSON objects containing an "error" field.
*/
let getErrorMessage = (error: JSON.t): string => {
    switch JSON.Decode.string(error) {
    | Some(message) => message
    | None =>
        switch JSON.Decode.object(error) {
        | Some(obj) =>
            // Retrieve the optional error field and decode it.
            // flatMap avoids creating a nested option because
            // JSON.Decode.string also returns an option.
            Dict.get(obj, "error")
                ->Option.flatMap(JSON.Decode.string)
                ->Option.getOr("An unexpected error occurred")
        | None => "An unexpected error occurred"
        }
    }
}