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

  (* parse a cell's text and evaluate it against the mock sheet *)
  let run s = eval (lookup cells) (Result.get_ok (Formula.parse_cell s))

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

  let function_test _ =
    assert_equal (VNum 6.) (run "=SUM(1, 2, 3)");
    assert_equal (VNum 2.) (run "=SUM(A1:A2)");             (* text in range skipped *)
    assert_equal (VNum 2.) (run "=AVG(A1:A2, B1)");         (* text and empty skipped *)
    assert_equal (VError Div_zero) (run "=AVG()");          (* csl length = 0 so divide by zero error*)
    assert_equal (VNum 1.) (run "=MIN(3, 1, 2)");           (* MIN testing *)
    assert_equal (VNum 0.) (run "=MIN()");                  (* MIN on no args -> 0 *)
    assert_equal (VNum 3.) (run "=MAX(3, 1, 2)");           (* MAX testing *)
    assert_equal (VNum 0.) (run "=MAX()");                  (* MAX on no args -> 0 *)
    assert_equal (VNum 1.) (run "=COUNT(A1:A2, B1)");       (* text and empty not counted *)
    assert_equal (VError Div_zero) (run "=SUM(A1:A3)");     (* error in range *)
    assert_equal (VError Value) (run "=SUM(A2)");           (* text passed directly *)
    assert_equal (VError Name) (run "=FOO(1)")              (* unknown function *)

  let display_test _ =
    assert_equal "5" (value_to_grid_display (VNum 5.));
    assert_equal "2.5" (value_to_grid_display (VNum 2.5));
    assert_equal "hi" (value_to_grid_display (VText "hi"));
    assert_equal "" (value_to_grid_display VEmpty);
    assert_equal "#DIV/0!" (value_to_grid_display (VError Div_zero));
    assert_equal "#PARSE!" (value_to_grid_display (VError Parse));
    assert_equal "#NAME?" (value_to_grid_display (VError Name));
    assert_equal "#VALUE!" (value_to_grid_display (VError Value));
    assert_equal "#CYCLE!" (value_to_grid_display (VError Cycle))

  let series = "Evaluator tests" >::: [
    "eval" >:: eval_test;
    "function test" >:: function_test;
    "display test" >:: display_test
  ]
end

let series = "CamlSheet tests" >::: [
  Formula_tests.series;
  Evaluator_tests.series
]

let () = run_test_tt_main series