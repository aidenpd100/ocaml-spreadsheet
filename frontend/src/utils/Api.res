/* HTTP response type */
type response

/* HTTP request configuration */
type requestOptions = {
  method: string,
  headers: dict<string>,
  body?: string,
}

/* JavaScript Fetch API bindings */
@val
external fetch: string => promise<response> = "fetch"

@val
external fetchWithOptions: (string, requestOptions) => promise<response> = "fetch"

@send
external json: response => promise<JSON.t> = "json"

@get
external isOk: response => bool = "ok"

@get
external status: response => int = "status"

/* Handles HTTP responses */
let handleResponse = async (response: response) => {
  let data = await json(response)

  if isOk(response) {
    Ok(data)
  } else {
    Error(data)
  }
}

/* GET request helper */
let get = async (url: string) => {
    try {
        let response = await fetch(url)
        await handleResponse(response)
    } catch {
        | _ => Error(JSON.Encode.string("Could not retrieve"))
    }
}

/* POST and PUT request helper */
let send = async (url: string, method: string, body: option<JSON.t>) => {
    try  {
        let headers = Dict.make()
        Dict.set(headers, "Content-Type", "application/json")

        let options = switch body {
        | Some(data) => {
            method,
            headers,
            body: JSON.stringify(data),
            }
        | None => {
            method,
            headers,
            }
        }

        let response = await fetchWithOptions(url, options)
        await handleResponse(response)

    } catch {
        | _ => Error(JSON.Encode.string("Could not send"))
    }
    
}

/* Decode cell arrays returned by the backend */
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

/* Health check */
let healthCheck = () => {
  get("/api/health_check")
}

/* Retrieve an individual cell */
let getCell = async (coord: string) => {
  let response = await get("/api/cells/" ++ coord)

  switch response {
  | Ok(data) =>
    switch CellData.decode(data) {
    | Some(cell) => Ok(cell)
    | None => Error(JSON.Encode.string("Invalid cell response"))
    }
  | Error(error) => Error(error)
  }
}

/* Retrieve cells within a range */
let getCells = async (~from: string, ~to_: string) => {
  let response = await get(
    "/api/cells?from=" ++ from ++ "&to=" ++ to_
  )

  decodeCellResponse(response, "cells")
}

/* Update a cell */
let updateCell = async (coord: string, raw: string) => {
  let body = JSON.Encode.object(
    Dict.fromArray([("raw", JSON.Encode.string(raw))])
  )

  let response = await send(
    "/api/cells/" ++ coord,
    "PUT",
    Some(body),
  )

  decodeCellResponse(response, "changed")
}

/* Retrieve undo and redo availability */
let getHistory = () => {
  get("/api/history")
}

/* Undo the previous edit */
let undo = async () => {
  let response = await send("/api/undo", "POST", None)
  decodeCellResponse(response, "changed")
}

/* Redo the previous edit */
let redo = async () => {
  let response = await send("/api/redo", "POST", None)
  decodeCellResponse(response, "changed")
}

/* Retrieve spreadsheet data for saving */
let saveSheet = () => {
  get("/api/save")
}

/* Load spreadsheet data */
let loadSheet = async (data: JSON.t) => {
  let response = await send("/api/load", "POST", Some(data))
  decodeCellResponse(response, "changed")
}

/* Extract a readable error message from an API response */
let getErrorMessage = (error: JSON.t): string => {
    switch JSON.Decode.string(error) {
    | Some(message) => message
    | None =>
        switch JSON.Decode.object(error) {
        | Some(obj) =>
            Dict.get(obj, "error")
                ->Option.flatMap(JSON.Decode.string)
                ->Option.getOr("An unexpected error occurred")
        | None => "An unexpected error occurred"
        }
    }
}