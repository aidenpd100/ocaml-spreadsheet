(* Handles HTTP requests from Api.res through the Dream router in main.ml.
   Uses Lwt for asynchronous operations and Yojson for JSON processing. *)

(** Converts JSON into an HTTP response, defaulting to HTTP 200 OK. *)
let json_response ?(status = `OK) json =
  Dream.json ~status (Yojson.Safe.to_string json)

(** Returns a JSON error response with the specified HTTP status. *)
let error_response status message =
  json_response ~status (`Assoc [("error", `String message)])

(** Retrieves an individual cell. Corresponds to Api.getCell. *)
let get_cell request =
  (* Extract the coordinate from the URL path. *)
  let coord = Dream.param request "coord" in
  match Coord.of_a1 coord with
  | Some coordinate ->
      let sheet = State.get_sheet () in
      (match Camlsheet.Sheet.get sheet coordinate with
      | Some cell ->
          json_response (Json.cell_to_json coordinate cell)
      | None ->
          json_response (Json.empty_cell_to_json coordinate))
  | None -> error_response `Bad_Request "Invalid Coordinate"

(** Retrieves stored cells within a range. Corresponds to Api.getCells. *)
let get_cells request =
  (* Extract optional query parameters from the URL:
     /api/cells?from=A1&to=Z100 *)
  let start_c = Dream.query request "from" in
  let end_c = Dream.query request "to" in
  match start_c, end_c with
  | Some s, Some e ->
    (match Coord.of_a1 s, Coord.of_a1 e with
    | Some s_coord, Some e_coord ->
      let sheet = State.get_sheet () in
      let cells_list = Camlsheet.Sheet.in_range sheet s_coord e_coord in
      let json_list =
        List.map (fun (coord, cell) ->
          Json.cell_to_json coord cell) cells_list in
      json_response (`Assoc [("cells", `List json_list)])
    | _ -> error_response `Bad_Request "Invalid Coordinate")
  | _ -> error_response `Bad_Request "Missing from or to parameter"

(** Updates a cell and returns affected cells. Corresponds to Api.updateCell. *)
let update_cell request =
  let coord = Dream.param request "coord" in
  match Coord.of_a1 coord with
  | Some coordinate ->
      (* Asynchronously retrieve the request body using Lwt monadic binding. *)
      let%lwt body = Dream.body request in
      (try
         let json = Yojson.Safe.from_string body in
         match Json.raw_of_json json with
         | Ok raw ->
             let sheet = State.get_sheet () in

             (* Sheet.set returns a new sheet and affected coordinates,
                including dependent cells. *)
             let updated_sheet, affected_coords =
               Camlsheet.Sheet.set sheet coordinate raw in

             State.push_sheet updated_sheet;

             (* Return only affected cells to avoid sending the entire sheet. *)
             json_response (`Assoc [
               ("changed", Json.changed_to_json
                 updated_sheet affected_coords)
             ])
         | Error message -> error_response `Bad_Request message
       with
       | Yojson.Json_error _ ->
           error_response `Bad_Request "Invalid JSON")
  | None -> error_response `Bad_Request "Invalid Coordinate"

(** Serializes the spreadsheet using Persistence.
    Api.saveSheet retrieves the JSON and FileUtils creates the download. *)
let save_sheet _request =
  let sheet = State.get_sheet () in
  json_response (Persistence.sheet_to_json sheet)

(** Reconstructs a spreadsheet from uploaded JSON.
    Corresponds to Api.loadSheet. *)
let load_sheet request =
  let%lwt body = Dream.body request in
  try
    let json = Yojson.Safe.from_string body in
    match Persistence.json_to_sheet json with
    | Ok new_sheet ->
        let old_sheet = State.get_sheet () in

        (* Replace the sheet and reset history after successful validation. *)
        State.replace_sheet new_sheet;

        (* Identify changed and cleared cells for frontend synchronization. *)
        let affected_list =
          Camlsheet.Sheet.diff old_sheet new_sheet in

        let affected_json =
          Json.changed_to_json new_sheet affected_list in

        json_response (`Assoc [("changed", affected_json)])
    | Error message ->
        error_response `Bad_Request message
  with
  | Yojson.Json_error _ ->
      error_response `Bad_Request "Invalid JSON"

(** Restores the previous spreadsheet version. Corresponds to Api.undo. *)
let undo _request =
  let old_sheet = State.get_sheet () in
  match State.undo () with
  | Ok () ->
    let new_sheet = State.get_sheet () in

    (* Compare spreadsheet versions to return only affected cells. *)
    let affected_cells =
      Camlsheet.Sheet.diff old_sheet new_sheet in

    let updated_json =
      Json.changed_to_json new_sheet affected_cells in

    json_response (`Assoc [("changed", updated_json)])
  | Error message -> error_response `Bad_Request message

(** Restores the next spreadsheet version. Corresponds to Api.redo. *)
let redo _request =
  let old_sheet = State.get_sheet () in
  match State.redo () with
  | Ok () ->
    let new_sheet = State.get_sheet () in
    let affected_cells =
      Camlsheet.Sheet.diff old_sheet new_sheet in

    let updated_json =
      Json.changed_to_json new_sheet affected_cells in

    json_response (`Assoc [("changed", updated_json)])
  | Error message -> error_response `Bad_Request message

(** Returns undo and redo availability through Api.getHistory.
    Used by ToolBar.res to enable or disable history buttons. *)
let get_history _request =
  let json = `Assoc [
    ("can_undo", `Bool (State.can_undo ()));
    ("can_redo", `Bool (State.can_redo ()))
  ] in
  json_response json

(** Checks server availability. Corresponds to Api.healthCheck. *)
let health_check _request =
  let data =
    `Assoc [
      ("status", `String "ok");
      ("message", `String "OcamlSheet server is running")
    ] in
  json_response data