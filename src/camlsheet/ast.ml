(* not used at the moment *)
open Ppx_compare_lib.Builtin   (* for [@@deriving equal] *)
open Sexplib0.Sexp_conv        (* for [@@deriving sexp] *)

(* basic math operators *)
type binop = Add | Sub | Mul | Div
[@@deriving equal, sexp]              (* getting an equal function for binop
                                         the sexp is gonna make the AST easier to read during debugging *)

(* the cells get parsed into an [expr] which is its own AST *)
type expr =
  | Num of float                      (* Numbers:    1    1.    1.1    .1    *)
  | Str of string                     (* cell text not recognized as a number or formula *)
  | Ref of Coord.t                    (* a reference to another cell by coordinates *)
  | Neg of expr                       (* unary minus *)
  | Binop of binop * expr * expr      (* operator on 2 expressions *)
  | Call of string * arg list         (* function names (stored in uppercase): SUM, AVG, MIN, MAX, COUNT  args defined below *)

and arg =                             (* arguments for calls; ex: SUM(1, A1:A10, -(MIN(10, -3))) *)
  | Expr of expr                      (* any of the expressions above are valid in a function call *)
  | Range of Coord.t * Coord.t        (* a 2D range of cells where both Coords are opposite corners - ranges are only valid as args *)
[@@deriving equal, sexp]              (* getting an equal function for [expr & arg]
                                          the sexp is gonna make the AST easier to read during debugging *)

(* matching the expr and adding cell refs to the accumulator *)
let rec refs_aux (e : expr) (acc : Coord.t list) : Coord.t list =
  match e with
  | Num _ | Str _ -> acc          (* no cell refs to add *)
  | Ref c -> c :: acc             (* add cell ref *)
  | Neg ex -> refs_aux ex acc     (* add cell refs from inner expr *)
  (* add cell refs on left and then same on right *)
  | Binop (_, l, r) -> refs_aux l acc |> refs_aux r
  (* iterating through args and adding their cell refs to the accumulator *)
  | Call (_, args) -> List.fold_left (fun acc arg -> refs_arg arg acc) acc args

and refs_arg (a : arg) (acc : Coord.t list) : Coord.t list =
  match a with
  | Expr ex -> refs_aux ex acc  (* add cell refs from inner expr *)
  (* range gives list of all coords in range (c1, c2) along both axes
     so just append that list to the accuulator *)
  | Range (c1, c2) -> (Coord.range c1 c2) @ acc

(* gets all the unique cell refs in an expression
   used for dependencies and cycle detection *)
let refs (e : expr) : Coord.t list =
  (* de-duplicating & sorting coords found in e *)
  List.sort_uniq Coord.compare (refs_aux e [])