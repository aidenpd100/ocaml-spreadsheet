open OUnit2
open Camlsheet

module Formula_tests = struct
  open Ast
  (* converts a1 form to coord *)
  let c s = Option.get (Coord.of_a1 s)

  let parse_test _ =
    (* multiplication binds tighter than addition *)
    assert_equal (Ok (Binop (Add, Num 1., Binop (Mul, Num 2., Num 3.)))) (Formula.parse "1+2*3");
    (* correctly distinguishing ints and decimals
       also division binds tighter than subtraction *)
    assert_equal (Ok (Binop (Div, Binop (Sub, Num 1.5, Num 2.), Num 3.))) (Formula.parse "(1.5-2)/3");
    (* unary minus on a cell ref *)
    assert_equal (Ok (Neg (Ref (c "A1")))) (Formula.parse "-A1");
    (* function name withs args: range, Expr arg w/ whitespace *)
    assert_equal
      (Ok (Call ("SUM", [ Range (c "A1", c "B2"); Expr (Num 5.) ])))
      (Formula.parse "SUM(A1:B2, 5)")

  let parse_error_test _ =
    (* lexer: invalid cell ref *)
    assert_bool "bad cell ref" (Result.is_error (Formula.parse "A0"));
    (* lexer: unexpected char - '#' not allowed in grammar *)
    assert_bool "bad character" (Result.is_error (Formula.parse "1#2"));
    (* parser error - no right expression on binop *)
    assert_bool "syntax error" (Result.is_error (Formula.parse "1+"))

  let parse_cell_test _ =
    assert_equal (Ok (Num 5.)) (Formula.parse_cell "5");       (* number *)
    assert_equal (Ok (Str "hi")) (Formula.parse_cell "hi");    (* text *)
    assert_equal (Ok (Str "--5")) (Formula.parse_cell "--5");  (* looks numeric but isn't ==> text *)
    assert_equal (Ok (Num 1.)) (Formula.parse_cell "=1")       (* formula *)

  let series = "Formula tests" >::: [
    "parse" >:: parse_test;
    "parse errors" >:: parse_error_test;
    "parse_cell" >:: parse_cell_test 
  ]
end

module Evaluator_tests = struct
  open Evaluator

  (* stub lookup function on a mock spreadsheet: (list of a1 * value) *)
  let lookup cells coord =
    match List.assoc_opt (Coord.to_a1 coord) cells with
    | Some v -> v
    | None -> VEmpty

  (* mock spreadsheet: (list of a1 * value) *)
  let cells = [ ("A1", VNum 2.); ("A2", VText "hi"); ("A3", VError Div_zero) ]

  let c s = Option.get (Coord.of_a1 s)

  let eval_test _ =
    let ev e = eval (lookup cells) e in
    (* atoms *)
    assert_equal (VNum 5.) (ev (Num 5.));             (* Num *)
    assert_equal (VText "hello") (ev (Str "hello"));  (* Str *)
    assert_equal (VText "hi") (ev (Ref (c "A2")));    (* Ref *)
    assert_equal VEmpty (ev (Ref (c "B1")));          (* Ref to empty cell *)
    (* Neg *)
    assert_equal (VNum (-1.)) (ev (Neg (Num 1.)));              (* number *)
    assert_equal (VNum 0.) (ev (Neg (Ref (c "B1"))));           (* empty *)
    assert_equal (VError Div_zero) (ev (Neg (Ref (c "A3"))));   (* error *)
    assert_equal (VError Value) (ev (Neg (Str "hi")));          (* text *)
    (* Binop for each operator *)
    assert_equal (VNum 12.) (ev (Binop (Add, Num 10., Num 2.)));
    assert_equal (VNum 8.) (ev (Binop (Sub, Num 10., Num 2.)));
    assert_equal (VNum 100.) (ev (Binop (Mul, Num 10., Num 10.)));
    assert_equal (VNum 5.) (ev (Binop (Div, Num 10., Num 2.)));
    assert_equal (VError Div_zero) (ev (Binop (Div, Num 10., Num 0.)));   (* divide by zero *)
    assert_equal (VNum 1.) (ev (Binop (Add, Ref (c "B1"), Num 1.)));      (* empty is 0 *)
    (* Binop: errors and text *)
    assert_equal (VError Div_zero) (ev (Binop (Add, Ref (c "A3"), Num 1.)));  (* left error *)
    assert_equal (VError Div_zero) (ev (Binop (Add, Num 1., Ref (c "A3"))));  (* right error *)
    assert_equal (VError Value) (ev (Binop (Add, Str "hi", Num 1.)));         (* left text *)
    assert_equal (VError Value) (ev (Binop (Add, Num 1., Str "hi")));         (* right text *)
    (* error (Ref A3 is the Div_zero error) takes higher precedence over error due to text *)
    assert_equal (VError Div_zero) (ev (Binop (Add, Ref (c "A3"), Str "hi")))

  let series = "Evaluator tests" >::: [
    "eval" >:: eval_test
  ]
end

let series = "CamlSheet tests" >::: [
  Formula_tests.series;
  Evaluator_tests.series
]

let () = run_test_tt_main series