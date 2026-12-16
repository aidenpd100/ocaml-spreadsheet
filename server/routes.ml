open Camlsheet

(** Converts a JSON value into an HTTP response. *)
let json_response ?(status = `OK) json =
  Dream.json ~status (Yojson.Safe.to_string json)

(** Returns an error message as a JSON response. *)
let error_response status message =
  json_response ~status
    (`Assoc [("error", `String message)])

let not_implemented _request =
  Dream.respond ~status:(`Status 501) "Not implemented yet"

let get_cell request = 
  let coord = Dream.param request "coord" in
  match Coord.of_a1 coord with 
  | Some coordinate -> 
      let sheet = State.get_sheet () in 
      (match Sheet.get sheet coordinate with
      | Some cell -> json_response (Json.cell_to_json coordinate cell)
      | None -> json_response (Json.empty_cell_to_json coordinate))
  | None -> error_response `Bad_Request "Invalid Coordinate"

let get_cells request = 
  let start_c = Dream.query request "from" in
  let end_c = Dream.query request "to" in
  match start_c, end_c with 
  | Some s, Some e -> 
    (match Coord.of_a1 s, Coord.of_a1 e with
    | Some s_coord, Some e_coord ->
      let sheet = State.get_sheet () in
      let cells_list = Sheet.in_range sheet s_coord e_coord in
      let json_list = List.map(fun (coord, cell) -> Json.cell_to_json coord cell) cells_list in
      json_response (`Assoc [("cells", `List json_list)])
      | _ -> error_response `Bad_Request "Invalid Coordinate")
  | _ -> error_response `Bad_Request "Missing from or to parameter"

let update_cell request =
  let coord = Dream.param request "coord" in
  match Coord.of_a1 coord with
  | Some coordinate ->
      let%lwt body = Dream.body request in
      (try
         let json = Yojson.Safe.from_string body in
         match Json.raw_of_json json with
         | Ok raw ->
             let sheet = State.get_sheet () in
             let updated_sheet, affected_coords =
               Sheet.set sheet coordinate raw in
             State.push_sheet updated_sheet;
             json_response (`Assoc [
               ("changed", Json.changed_to_json updated_sheet affected_coords)
             ])
         | Error message -> error_response `Bad_Request message
       with
       | Yojson.Json_error _ ->
           error_response `Bad_Request "Invalid JSON")
  | None -> error_response `Bad_Request "Invalid Coordinate"


(* TODO *)
let save_sheet = not_implemented

(* TODO *)
let load_sheet = not_implemented

(* TODO *)
let undo = not_implemented

(* TODO *)
let redo = not_implemented

(* TODO *)
let get_history = not_implemented

let health_check _request = 
  let data = 
    `Assoc [
      ("status", `String "ok");
      ("message", `String "OcamlSheet server is running")
      
    ] in
  json_response data
    