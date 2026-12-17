open Ppx_compare_lib.Builtin   (* for [@@deriving equal] *)
open Sexplib0.Sexp_conv        (* for [@@deriving sexp] *)
open Ast

type error = Div_zero | Parse | Name | Value | Cycle
[@@deriving equal, sexp]

(* the 4 evaluation variants : number, text, empty, error *)
type value =
  | VNum of float
  | VText of string
  | VEmpty
  | VError of error
[@@deriving equal, sexp]

(* extracts the number from a value; empty counts as 0.
   note - text and errors are handled before this is called
   so the last case never runs
   just there for robustness *)
let num_cleaner (v : value) : float =
  match v with
  | VNum n -> n
  | VEmpty -> 0.
  | VText _ | VError _ -> 0.

(* gets the first error (option) in an evaluated list of args *)
let find_first_error_opt (args : value list) : value option =
  (* finds the first error and returns it as an option *)
  List.find_map
    (fun arg -> match arg with
    | VError e -> Some (VError e)
    | _ -> None)
    args

(* aux function for the Call match in the eval function *)
let apply_function (name : string) (values : value list) : value =
  (* first - propogate error if one exists *)
  match find_first_error_opt values with
  | Some err -> err
  | None ->
    (* next - although text from a range got skipped,
       if an cell ref stand-alone arg evaluates to a text value, that's a value error b/c
       we decided we want our functions to work only on numbers 
       so check if there's any text left *)
    if List.exists (fun v -> match v with VText _ -> true | _ -> false) values then
      VError Value
    else
      (* now we need the actual numbers for our functions
         so it's getting all of the actual numbers from values 
         and skipping empty cells *)
      let nums = List.filter_map (fun v -> match v with VNum n -> Some n | _ -> None) values in
      (* match the function name *)
      (match name with
        (* SUM -> add up the nums *)
        | "SUM" -> VNum (List.fold_left (+.) 0. nums)
        (* AVG -> check for a division by zero - then average the nums *)
        | "AVG" ->
          let nums_len = List.length nums in
          if (nums_len = 0) then
            VError Div_zero
          else
            VNum ((List.fold_left (+.) 0. nums) /. (Int.to_float nums_len))
        (* MIN -> find minimum num *)
        | "MIN" ->
          (match nums with
          | [] -> VNum 0.
          | first_num :: t -> VNum (List.fold_left Float.min first_num t))
        (* MAX -> find maximum num *)
        | "MAX" ->
          (match nums with
          | [] -> VNum 0.
          | first_num :: t -> VNum (List.fold_left Float.max first_num t))
        (* COUNT -> count the number of elements *)
        | "COUNT" -> VNum (Int.to_float (List.length nums))
        (* function name doesn't match -> name error *)
        | _ -> VError Name)

(* main evaluator
   lookup - the function that gets us the value of a cell
   e - the AST (generated from the parser) we're evaluating *)
let rec eval (lookup : Coord.t -> value) (e : Ast.expr) : value =
  match e with
  | Num n -> VNum n     (* Num is a number*)
  | Str s -> VText s    (* Str is text *)
  | Ref c -> lookup c   (* cell reference is whatever the lookup says it's value is *)
  (* Neg is the negation of whatever number inner expression evaluates to *)
  | Neg v ->
    (* value inside negation must be a number, o/w error *)
    (match eval lookup v with
     | VNum f -> VNum (Float.neg f)   (* number -> negated number *)
     | VEmpty -> VNum 0.              (* empty cells treated as zero -> zero *)
     | VError e -> VError e           (* propogate error *)
     | VText _ -> VError Value)       (* text (not a number) -> value error *)
  (* perform the binary operator on the evaluation of left and right exprs *)
  | Binop (op, l, r) ->
    (* first - evaluate l and r *)
    (match eval lookup l, eval lookup r with
    (* next - handle all the error situations *)
     | VError e, _ -> VError e     (* error on the left -> propogate it (takes priority if both sides have errors) *)
     | _, VError e -> VError e     (* error on the right -> propogate it*)
     | VText _, _ -> VError Value  (* text on left -> value error *)
     | _, VText _ -> VError Value  (* text on right -> value error *)
     (* now we know : left and right values are either numbers of empty (will treat as zero) *)
     | lval, rval ->
       (* extracting the nums out of the left and right and treating empty as 0 *)
       let lv, rv = num_cleaner lval, num_cleaner rval in
       (* finally - performing the binary operation *)
       (match op with
        | Add -> VNum (lv +. rv)
        | Sub -> VNum (lv -. rv)
        | Mul -> VNum (lv *. rv)
        (* check for divide by zero b/c float division by zero gives infinity
           then perform the division *)
        | Div -> if rv = 0. then VError Div_zero else VNum (lv /. rv)))
  (* this is a function call w/ a function name (not validated) and the arguments as a comma separated list *)
  | Call (name, args) ->
    (* evaluate each argument and put em all in a list *)
    let values =
      (* small challenge here : range returns a list
        so we wrap the exprs in a list as well
        and then join em all *)
      List.concat_map
        (fun arg ->
          match arg with
          | Expr e -> [ eval lookup e ] (* evaluate expr and wrap in list *)
          | Range (a, b) ->
            (* first - get a list of cell evaluations in the range
               next - filter out text b/c functions over ranges skip text
               ex: you sum a column with a text header -> that header gets ignored *)
            List.filter
              (fun v -> match v with VText _ -> false | _ -> true)
              (List.map lookup (Coord.range a b))) 
        args in
      (* Now we can try to run the function w/ our args
         1. check for errors in values
         2. match the function name
         3. apply it *)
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
  (* %.10g 
     drops trailing "." so whole numbers are displayed like integers
     decimals stay decimals
     and it rounds float noise so ex: 0.1 +. 0.2 shows as "0.3" not 0.300000000001. *)
  | VNum n -> Printf.sprintf "%.10g" n
  | VText s -> s  (* text -> the string it has *)
  | VEmpty -> ""  (* empty -> an empty string*)
  | VError e -> error_to_string e (* error -> convert to string form *)