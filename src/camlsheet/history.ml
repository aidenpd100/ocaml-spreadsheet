(* A zipper over states: past, current, and future *)
type 'a t = { past : 'a list; current : 'a; future : 'a list; limit : int }

let default_limit = 100

(* The first [n] elements of [l] *)
let rec take n l =
  match l with
  | x :: rest when n > 0 -> x :: take (n - 1) rest
  | _ -> []

let create x = { past = []; current = x; future = []; limit = default_limit }
let current h = h.current

let push h x =
  (* A new edit ruins the undone states so future is dropped *)
  { h with past = take h.limit (h.current :: h.past); current = x; future = [] }

let undo h =
  match h.past with
  | [] -> None
  | prev :: past ->
      Some { h with past; current = prev; future = h.current :: h.future }

let redo h =
  match h.future with
  | [] -> None
  | next :: future ->
      Some { h with past = h.current :: h.past; current = next; future }

let can_undo h = match h.past with [] -> false | _ -> true
let can_redo h = match h.future with [] -> false | _ -> true

let with_limit n h =
  let limit = max n 0 in
  { h with limit; past = take limit h.past }
