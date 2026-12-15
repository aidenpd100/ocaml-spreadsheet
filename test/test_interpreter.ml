open OUnit2
open Camlsheet

module Formula_tests = struct
  open Ast
  (* converts a1 form to coord *)
  let c s = Option.get (Coord.of_a1 s)

  let parse_test _ =
    (* each case is (input, expected AST) *)
    let cases = [
      (* multiplication binds tighter than addition *)
      ("1+2*3", Binop (Add, Num 1., Binop (Mul, Num 2., Num 3.)));
      (* correctly distinguishing ints and decimals
         also division binds tighter than subtraction *)
      ("(1.5-2)/3", Binop (Div, Binop (Sub, Num 1.5, Num 2.), Num 3.));
      (* unary minus on a cell ref *)
      ("-A1", Neg (Ref (c "A1")));
      (* function name withs args: range, Expr arg w/ whitespace *)
      ("SUM(A1:B2, 5)", Call ("SUM", [ Range (c "A1", c "B2"); Expr (Num 5.) ]))
    ] in
    List.iter (fun (s, expected) ->
      assert_equal (Ok expected) (Formula.parse s)
    ) cases

  let parse_error_test _ =
    (* each case is (description, input) *)
    let cases = [
      ("bad cell ref", "A0");       (* lexer: invalid cell ref *)
      ("bad character", "1#2");     (* lexer: unexpected char - '#' not allowed in grammar *)
      ("syntax error", "1+")        (* parser error - no right expression on binop *)
    ] in
    List.iter (fun (name, s) ->
      assert_bool name (Result.is_error (Formula.parse s))
    ) cases

  let parse_cell_test _ =
    (* each case is (cell text, expected AST) *)
    let cases = [
      ("5", Num 5.);       (* number *)
      ("hi", Str "hi");    (* text *)
      ("--5", Str "--5");  (* looks numeric but isn't ==> text *)
      ("=1", Num 1.)       (* formula *)
    ] in
    List.iter (fun (s, expected) ->
      assert_equal (Ok expected) (Formula.parse_cell s)
    ) cases

  let series = "Formula tests" >::: [
    "parse" >:: parse_test;
    "parse errors" >:: parse_error_test;
    "parse_cell" >:: parse_cell_test 
  ]
end

module Evaluator_tests = struct
  open Evaluator
  open Ast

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
      (* each case is (name, expected value, expression) *)
      let cases = [
        (* atoms *)
        ("Num", VNum 5., Num 5.);
        ("Str", VText "hello", Str "hello");
        ("Ref", VText "hi", Ref (c "A2"));
        ("Ref to empty cell", VEmpty, Ref (c "B1"));
        (* Neg *)
        ("Neg number", VNum (-1.), Neg (Num 1.));
        ("Neg empty", VNum 0., Neg (Ref (c "B1")));
        ("Neg error", VError Div_zero, Neg (Ref (c "A3")));
        ("Neg text", VError Value, Neg (Str "hi"));
        (* Binop for each operator *)
        ("Add", VNum 12., Binop (Add, Num 10., Num 2.));
        ("Sub", VNum 8., Binop (Sub, Num 10., Num 2.));
        ("Mul", VNum 100., Binop (Mul, Num 10., Num 10.));
        ("Div", VNum 5., Binop (Div, Num 10., Num 2.));
        ("divide by zero", VError Div_zero, Binop (Div, Num 10., Num 0.));
        ("empty is 0", VNum 1., Binop (Add, Ref (c "B1"), Num 1.));
        (* Binop: errors and text *)
        ("left error", VError Div_zero, Binop (Add, Ref (c "A3"), Num 1.));
        ("right error", VError Div_zero, Binop (Add, Num 1., Ref (c "A3")));
        ("left text", VError Value, Binop (Add, Str "hi", Num 1.));
        ("right text", VError Value, Binop (Add, Num 1., Str "hi"));
        (* error (Ref A3 is the Div_zero error) takes higher precedence over error due to text *)
        ("error beats text", VError Div_zero, Binop (Add, Ref (c "A3"), Str "hi"))
      ] in
      List.iter (fun (name, expected, e) ->
        assert_equal ~msg:name expected (ev e)
      ) cases

  let function_test _ =
    (* each case is (cell text, expected value) *)
    let cases = [
      ("=SUM(1, 2, 3)", VNum 6.);
      ("=SUM(A1:A2)", VNum 2.);             (* text in range skipped *)
      ("=AVG(A1:A2, B1)", VNum 2.);         (* text and empty skipped *)
      ("=AVG()", VError Div_zero);          (* csl length = 0 so divide by zero error*)
      ("=MIN(3, 1, 2)", VNum 1.);           (* MIN testing *)
      ("=MIN()", VNum 0.);                  (* MIN on no args -> 0 *)
      ("=MAX(3, 1, 2)", VNum 3.);           (* MAX testing *)
      ("=MAX()", VNum 0.);                  (* MAX on no args -> 0 *)
      ("=COUNT(A1:A2, B1)", VNum 1.);       (* text and empty not counted *)
      ("=SUM(A1:A3)", VError Div_zero);     (* error in range *)
      ("=SUM(A2)", VError Value);           (* text passed directly *)
      ("=FOO(1)", VError Name)              (* unknown function *)
    ] in
    List.iter (fun (s, expected) ->
      assert_equal ~msg:s expected (run s)
    ) cases

  let display_test _ =
    (* each case is (value, expected grid text) *)
    let cases = [
      (VNum 5., "5");
      (VNum 2.5, "2.5");
      (VText "hi", "hi");
      (VEmpty, "");
      (VError Div_zero, "#DIV/0!");
      (VError Parse, "#PARSE!");
      (VError Name, "#NAME?");
      (VError Value, "#VALUE!");
      (VError Cycle, "#CYCLE!")
    ] in
    List.iter (fun (v, expected) ->
      assert_equal ~msg:expected expected (value_to_grid_display v)
    ) cases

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