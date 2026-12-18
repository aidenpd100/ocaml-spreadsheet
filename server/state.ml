(* history is a mutable state thats a History.t of type Sheet.t 
   starting w/ an empty sheet *)
let history : Camlsheet.Sheet.t Camlsheet.History.t ref = ref (Camlsheet.History.create Camlsheet.Sheet.empty)

(* the frontend sees the current sheet 
   note - () is needed so the current version doesn't get precomputed at the start *)
let get_sheet () = Camlsheet.History.current !history

(* a new edit -> history is updated so new edit is 'current' and original 'current' is in the past
   it also clears the future so no redo's can occur immediately following an edit
   note - () is needed so the edited version doesn't get precomputed at the start *)
let push_sheet sheet = history := Camlsheet.History.push !history sheet

(* a loaded file: start a new history with loaded file as the 'current' *)
let replace_sheet sheet = history := Camlsheet.History.create sheet

(* going back to the previous version of the sheet 
   note - () is needed so the undone version doesn't get precomputed at the start *)
let undo () =
  match Camlsheet.History.undo !history with
  (* undo occured -> update state *)
  | Some h ->
    history := h;
    Ok ()
  (* undo couldn't be performed -> error *)
  | None -> Error "Nothing to undo."

(* restoring most recent undone version of the sheet 
   note - () is needed so the redone version doesn't get precomputed at the start *)
let redo () =
  match Camlsheet.History.redo !history with
  (* redo occured -> update state *)
  | Some h ->
    history := h;
    Ok ()
  (* redo couldn't be performed -> error *)
  | None -> Error "Nothing to redo."

(* safeguards for the frontend so we don't have to hit the error cases *)
let can_undo () = Camlsheet.History.can_undo !history
let can_redo () = Camlsheet.History.can_redo !history