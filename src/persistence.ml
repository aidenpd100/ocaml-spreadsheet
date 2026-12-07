(** Handles saving and loading spreadsheets across sessions.
    Converts spreadsheet data to and from JSON and manages
    reading and writing spreadsheet files. *)

(** Converts a spreadsheet into JSON for saving.
    Stores cell coordinates and raw inputs rather than
    calculated values, which can be recomputed when loading. *)
let sheet_to_json (sheet : Camlsheet.Sheet.t) : Yojson.Safe.t =
  let sheet_raw = Camlsheet.Sheet.to_raw sheet in
  let cells_json = List.map (fun (coord, raw) ->
    `Assoc [
      ("coord", `String (Coord.to_a1 coord));
      ("raw", `String raw)
    ]
  ) sheet_raw in
  `Assoc [("cells", `List cells_json)]

(** Reconstructs a spreadsheet from saved JSON.
    Returns [Ok sheet] if the JSON is valid, or [Error message]
    if the data is missing, malformed, or invalid. *)
let json_to_sheet (json : Yojson.Safe.t) : (Camlsheet.Sheet.t, string) result =
  match json with
  | `Assoc fields -> (
      match List.assoc_opt "cells" fields with
      | Some (`List cells_json) ->
          let rec process_cells acc = function
            | [] -> Ok (Camlsheet.Sheet.of_raw (List.rev acc))
            | cell_json :: rest -> (
                match Json.json_to_cell cell_json with
                | Ok (coord, raw) ->
                    process_cells ((coord, raw) :: acc) rest
                | Error msg -> Error msg
              )
          in 
          process_cells [] cells_json
      | Some _ -> Error "The 'cells' field must be a JSON array."
      | None -> Error "Missing 'cells' field in JSON object."
    )
  | _ -> Error "Expected a JSON object."

(** Saves a spreadsheet as JSON to the specified file path.
    Returns [Ok ()] if the file is saved successfully, or
    [Error message] if the file cannot be written. *)
let save_sheet (file_path : string) (sheet : Camlsheet.Sheet.t) : (unit, string) result =
  try
    let json = sheet_to_json sheet in
    Yojson.Safe.to_file file_path json;
    Ok ()
  with
  | Sys_error msg -> Error ("Failed to save spreadsheet: " ^ msg)

(** Loads a spreadsheet from the specified file path.
    Returns [Ok sheet] if the file is successfully read and
    reconstructed, or [Error message] if loading fails. *)
let load_sheet (file_path : string) : (Camlsheet.Sheet.t, string) result =
  try
    let json = Yojson.Safe.from_file file_path in
    json_to_sheet json
  with
  | Sys_error msg -> Error ("Failed to load spreadsheet: " ^ msg)
  | Yojson.Json_error msg -> Error ("Invalid JSON: " ^ msg)