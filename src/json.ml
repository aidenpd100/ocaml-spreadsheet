(** Handles JSON conversion between the OCaml backend and frontend.
    Converts spreadsheet cells into JSON and extracts user input
    from incoming JSON requests. *)

let empty_cell_to_json (coord : Coord.t) : Yojson.Safe.t =
  let open Yojson.Safe in
    `Assoc [
          ("coord", `String (Coord.to_a1 coord));
          ("raw", `String "");
          ("value", `String "");
          ("type", `String "empty");
        ]

(** Converts a single cell into JSON containing its coordinate,
    raw input, displayed value, and value type. *)
let cell_to_json (coord : Coord.t) (cell : Camlsheet.Sheet.cell) : Yojson.Safe.t =
  let open Yojson.Safe in
  `Assoc [
    ("coord", `String (Coord.to_a1 coord));
    ("raw", `String cell.raw);
    ("value", `String (Camlsheet.Evaluator.value_to_grid_display cell.value));
    ("type", `String (match cell.value with
                      | Camlsheet.Evaluator.VNum _ -> "number"
                      | Camlsheet.Evaluator.VText _ -> "string"
                      | Camlsheet.Evaluator.VError _ -> "error"
                      | Camlsheet.Evaluator.VEmpty -> "empty"))
  ]

let json_to_cell (json : Yojson.Safe.t) : (Coord.t * string, string) result =
  match json with
  | `Assoc fields -> (
      match List.assoc_opt "raw" fields,
      List.assoc_opt "coord" fields with
      | Some (`String raw), Some (`String coord_str) -> (
          match Coord.of_a1 coord_str with
          | Some coord -> Ok (coord, raw)
          | None -> Error "Invalid cell coordinate."
        )
      | None, _ -> Error "Missing 'raw' field in JSON object."
      | _, None -> Error "Missing 'coord' field in JSON object."
      | Some (`String _), Some _ -> Error "The 'coord' field must be a string."
      | Some _, _ -> Error "The 'raw' field must be a string."
    )
  | _ -> Error "Expected a JSON object."

(** Converts all affected cells into JSON after a spreadsheet update.
    Uses the updated sheet and a list of affected coordinates to
    retrieve their current values. Includes cleared cells so the
    frontend knows which cells to remove. *)
let changed_to_json (affected_sheet : Camlsheet.Sheet.t) (affected_coords : Coord.t list) : Yojson.Safe.t =
  `List (List.map (fun coord ->
    match Camlsheet.Sheet.get affected_sheet coord with
    | Some cell -> cell_to_json coord cell
    | None -> empty_cell_to_json coord) 
    affected_coords)

(** Extracts the raw input from a JSON object.
    Returns [Ok raw] if the input is valid, or [Error message]
    if the raw field is missing or is not a string. *)
let raw_of_json (json : Yojson.Safe.t) : (string, string) result =
  match json with
  | `Assoc fields -> (
      match List.assoc_opt "raw" fields with
      | Some (`String raw) -> Ok raw
      | Some _ -> Error "The 'raw' field must be a string."
      | None -> Error "Missing 'raw' field in JSON object."
    )
  | _ -> Error "Expected a JSON object."
