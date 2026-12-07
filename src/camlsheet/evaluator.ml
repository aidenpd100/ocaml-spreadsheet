open Ppx_compare_lib.Builtin   (* for [@@deriving equal] *)
open Sexplib0.Sexp_conv        (* for [@@deriving sexp] *)
open Ast

type error = Div_zero | Parse | Name | Value | Cycle
[@@deriving equal, sexp]

type value =
  | VNum of float
  | VText of string
  | VEmpty
  | VError of error
[@@deriving equal, sexp]

(* extracts the number from a value; empty counts as 0.
   Text and errors are handled before this is called, so the last case never runs. *)
let num_cleaner (v : value) : float =
  match v with
  | VNum n -> n
  | VEmpty -> 0.
  | VText _ | VError _ -> 0.

let find_first_error_opt (args : value list) : value option =
  List.find_map
    (fun arg -> match arg with
    | VError e -> Some (VError e)
    | _ -> None)
    args

let apply_function (name : string) (values : value list) : value =
  (* first - propogate error if one exists *)
  match find_first_error_opt values with
  | Some err -> err
  | None ->
    (* text is not allowed on these functions - value error *)
    if List.exists (fun v -> match v with VText _ -> true | _ -> false) values then
      VError Value
    else
      (* skipping empty cells and getting all of the actual numbers from values *)
      let nums = List.filter_map (fun v -> match v with VNum n -> Some n | _ -> None) values in
      (match name with
        (* SUM -> sum the nums *)
        | "SUM" -> VNum (List.fold_left (+.) 0. nums)
        (* check for divide by zero - then average the nums *)
        | "AVG" ->
          let nums_len = List.length nums in
          if (nums_len = 0) then
            VError Div_zero
          else
            VNum ((List.fold_left (+.) 0. nums) /. (Int.to_float nums_len))
        (* find minimum num *)
        | "MIN" ->
          (match nums with
          | [] -> VNum 0.
          | first_num :: t -> VNum (List.fold_left Float.min first_num t))
        (* find maximum num *)
        | "MAX" ->
          (match nums with
          | [] -> VNum 0.
          | first_num :: t -> VNum (List.fold_left Float.max first_num t))
        (* count the number of elements*)
        | "COUNT" -> VNum (Int.to_float (List.length nums))
        | _ -> VError Name)

let rec eval (lookup : Coord.t -> value) (e : Ast.expr) : value =
  match e with
  | Num n -> VNum n
  | Str s -> VText s
  | Ref c -> lookup c
  | Neg v ->
    (* value inside negation must be a number, otherwise error *)
    (match eval lookup v with
     | VNum f -> VNum (Float.neg f)
     | VEmpty -> VNum 0.          (* empty cells treated as zero *)
     | VError e -> VError e
     | VText _ -> VError Value)   (* value error if it's not a number *)
  | Binop (op, l, r) ->
    (* evaluate l and r *)
    (match eval lookup l, eval lookup r with
     | VError e, _ -> VError e     (* error on the left (takes priority if both sides have errors) *)
     | _, VError e -> VError e     (* error on the right *)
     | VText _, _ -> VError Value  (* text on either side is the same error *)
     | _, VText _ -> VError Value
     (* either numbers or empty, which is zero *)
     | lval, rval ->
       let lv, rv = num_cleaner lval, num_cleaner rval in
       (match op with
        | Add -> VNum (lv +. rv)
        | Sub -> VNum (lv -. rv)
        | Mul -> VNum (lv *. rv)
        | Div -> if rv = 0. then VError Div_zero else VNum (lv /. rv)))
  | Call (name, args) ->
    let values =
      (* range returns a list so we wrap expr in a list as well and then join them *)
      List.concat_map
        (fun arg ->
          match arg with
          | Expr e -> [ eval lookup e ]
          | Range (a, b) ->
            (* filtering out text b/c functions skip them *)
            List.filter
              (fun v -> match v with VText _ -> false | _ -> true)
              (List.map lookup (Coord.range a b))) 
        args in
        (* check for errors in values
        match the function name and apply it *)
        apply_function name values

(* each error type gets its own string repr for the UI *)
let error_to_string (e : error) : string =
  match e with
  | Div_zero -> "#DIV/0!"
  | Parse -> "#PARSE!"
  | Name -> "#NAME?"
  | Value -> "#VALUE!"
  | Cycle -> "#CYCLE!"

(* string reprs for each value for the UI *)
let value_to_grid_display (v : value) : string =
  match v with
  (* %.10g drops trailing "." so whole numbers are displayed like integers
     decimals stay decimals
     and it rounds float noise, so 0.1 +. 0.2 shows as "0.3". *)
  | VNum n -> Printf.sprintf "%.10g" n
  | VText s -> s
  | VEmpty -> ""
  | VError e -> error_to_string e