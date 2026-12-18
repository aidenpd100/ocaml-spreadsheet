(* A zipper over states: past, current, and future.
   past: earlier states, most recent first.
   future: undone states, the next one to redo first.
   'a means it works for any state type; the server uses Sheet.t. *)
type 'a t = { past : 'a list; current : 'a; future : 'a list; limit : int }

(* how many past states to keep *)
let default_limit = 100

(* The first [n] elements of [l]. Not tail-recursive, but it never goes
   deeper than the limit. *)
let rec take n l =
  match l with
  | x :: rest when n > 0 -> x :: take (n - 1) rest
  | _ -> []

(* a history with nothing to undo or redo *)
let create x = { past = []; current = x; future = []; limit = default_limit }
let current h = h.current

let push h x =
  (* the old current goes on top of past, trimmed to the limit; x becomes current.
     A new edit ruins the undone states so future is dropped *)
  { h with past = take h.limit (h.current :: h.past); current = x; future = [] }

(* step back: the top of past becomes current, and the old current moves to
   the top of future. None when there is nothing to undo. O(1). *)
let undo h =
  match h.past with
  | [] -> None
  | prev :: past ->
      (* past here is punning for past = past, the tail from the pattern *)
      Some { h with past; current = prev; future = h.current :: h.future }

(* the mirror image of undo *)
let redo h =
  match h.future with
  | [] -> None
  | next :: future ->
      Some { h with past = h.current :: h.past; current = next; future }

(* whether the lists are non-empty, so the UI can disable the buttons *)
let can_undo h = match h.past with [] -> false | _ -> true
let can_redo h = match h.future with [] -> false | _ -> true

(* change the limit; a negative limit counts as 0, and past is trimmed now *)
let with_limit n h =
  let limit = max n 0 in
  { h with limit; past = take limit h.past }