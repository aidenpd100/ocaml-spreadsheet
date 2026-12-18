(* parsed is always [Formula.parse_cell raw], and value is recomputed whenever the cell or anything it reads changes *)
type cell = {
  raw : string;                          (* exactly what the user typed *)
  parsed : (Ast.expr, string) result;    (* Ok ast, or Error msg for a parse error *)
  value : Evaluator.value;               (* current computed value *)
}

(* parsed always comes from raw, so cells with equal raw text have equal
   parsed values; comparing raw and value is enough *)
let equal_cell (a : cell) (b : cell) : bool =
  String.equal a.raw b.raw && Evaluator.equal_value a.value b.value

(* the general Depgraph library, instantiated with coordinates as keys *)
module Graph = Depgraph.Make (Coord)

(* Stdlib map keyed by coordinates. Coord.compare orders by row, then column,
   so iterating the map visits cells in row-major order. *)
module CMap = Map.Make (Coord)

(* cells: only non-empty cells are stored.
   graph: which cells read which *)
type t = { cells : cell CMap.t; graph : Graph.t }

let empty = { cells = CMap.empty; graph = Graph.empty }

(* None for an empty cell *)
let get (s : t) (c : Coord.t) : cell option = CMap.find_opt c s.cells

(* gives the current value at c, with missing cells reading as empty.
   This is the lookup function handed to Evaluator.eval *)
let lookup (cells : cell CMap.t) (c : Coord.t) : Evaluator.value =
  match CMap.find_opt c cells with
  | Some cell -> cell.value
  | None -> Evaluator.VEmpty

let value (s : t) (c : Coord.t) : Evaluator.value = lookup s.cells c

(* every stored cell as (coord, cell) pairs, sorted by coord (row-major) *)
let to_list (s : t) : (Coord.t * cell) list = CMap.bindings s.cells

let graph (s : t) : Graph.t = s.graph

(* stored cells inside the rectangle with corners a and b, in row-major order *)
let in_range (s : t) (a : Coord.t) (b : Coord.t) : (Coord.t * cell) list =
  (* min/max so the corners can be given in either order *)
  let lo_row = min (Coord.get_row a) (Coord.get_row b) in
  let hi_row = max (Coord.get_row a) (Coord.get_row b) in
  let lo_col = min (Coord.get_col a) (Coord.get_col b) in
  let hi_col = max (Coord.get_col a) (Coord.get_col b) in
  let inside (c, _) =
    let r = Coord.get_row c and col = Coord.get_col c in
    lo_row <= r && r <= hi_row && lo_col <= col && col <= hi_col
  in
  (* scans all stored cells: fine at spreadsheet sizes *)
  List.filter inside (to_list s)

(* empty or whitespace-only input clears the cell *)
let is_blank (raw : string) : bool = String.equal (String.trim raw) ""

(* store the new input and record what it reads. The stored value is a placeholder; recalc always overwrites it. A blank input removes the cell but keeps it as a graph key, so cells that read it still recalculate and see [VEmpty]. Takes a (coord, raw) pair so it can be used directly in List.fold_left in set_many *)
let store_input (s : t) ((c, raw) : Coord.t * string) : t =
  if is_blank raw then { cells = CMap.remove c s.cells; graph = Graph.remove s.graph c }
  else
    let parsed = Formula.parse_cell raw in
    (* every cell the formula reads, ranges expanded (from Ast);
       a parse error reads nothing *)
    let deps = match parsed with Ok e -> Ast.refs e | Error _ -> [] in
    {
      cells = CMap.add c { raw; parsed; value = Evaluator.VEmpty } s.cells;
      graph = Graph.set_deps s.graph c deps;
    }

let cycle_error = Evaluator.VError Evaluator.Cycle

(* Recompute the cell at c from the values currently in cells. If it reads a cell that is #CYCLE, it is #CYCLE too, so "depends on a cycle" gives the same answer whether or not the cycle is part of this particular recalculation *)
let compute (graph : Graph.t) (cells : cell CMap.t) (c : Coord.t) : cell CMap.t =
  match CMap.find_opt c cells with
  | None -> cells (* a cleared cell: nothing to store *)
  | Some cell ->
      (* does any cell that c reads currently show #CYCLE? *)
      let reads_cycle =
        List.exists
          (fun d -> Evaluator.equal_value (lookup cells d) cycle_error)
          (Graph.deps graph c)
      in
      let value =
        if reads_cycle then cycle_error
        else
          match cell.parsed with
          | Ok e -> Evaluator.eval (lookup cells) e
          | Error _ -> Evaluator.VError Evaluator.Parse
      in
      (* record update with punning: a copy of cell with value = value *)
      CMap.add c { cell with value } cells

(* set a stored cell's value to #CYCLE; cleared cells are skipped *)
let mark_cycle (cells : cell CMap.t) (c : Coord.t) : cell CMap.t =
  match CMap.find_opt c cells with
  | None -> cells
  | Some cell -> CMap.add c { cell with value = cycle_error } cells

(* plan, evaluate in topological order (each cell reads values already updated earlier in this fold), mark cycles, and report what changed *)
let recalc (s : t) (starts : Coord.t list) : t * Coord.t list =
  let plan = Graph.recalc_plan_many s.graph starts in
  (* compute s.graph is partial application: a function from cells and a
     coord to new cells, which is the shape fold_left needs *)
  let cells = List.fold_left (compute s.graph) s.cells plan.order in
  let cells = List.fold_left mark_cycle cells plan.in_cycle in
  (* the graph is unchanged by recalculation; only the cells are replaced *)
  ({ s with cells }, plan.order @ plan.in_cycle)

(* one cell: store it, then recalculate starting from that cell *)
let set (s : t) (c : Coord.t) (raw : string) : t * Coord.t list =
  recalc (store_input s (c, raw)) [ c ]

(* Store every input first (later inputs for the same cell overwrite earlier ones), then recalculate everything affected in a single plan *)
let set_many (s : t) (inputs : (Coord.t * string) list) : t * Coord.t list =
  recalc (List.fold_left store_input s inputs) (List.map fst inputs)

(* load: rebuild a sheet from saved raw inputs; values are always recomputed *)
let of_raw (inputs : (Coord.t * string) list) : t = fst (set_many empty inputs)

(* save: only the raw text of each cell, never computed values *)
let to_raw (s : t) : (Coord.t * string) list = List.map (fun (c, cell) -> (c, cell.raw)) (to_list s)

(* coords whose cell differs between a and b; used after undo/redo to tell
   the frontend what to repaint *)
let diff (a : t) (b : t) : Coord.t list =
  (* == is physical equality: the exact same value in memory, checked instantly *)
  if a == b then [] (* same sheet, e.g. undo with nothing to undo *)
  else
    (* merge calls the function for every coord in either sheet; None drops
       it from the result, Some () keeps it *)
    CMap.merge
      (fun _ x y ->
        match (x, y) with
        | Some x, Some y when equal_cell x y -> None
        | None, None -> None
        | _ -> Some ())  (* differs, or present in only one sheet *)
      a.cells b.cells
    |> CMap.bindings |> List.map fst