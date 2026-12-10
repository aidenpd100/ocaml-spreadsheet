open OUnit2
open Camlsheet

(* "B12" -> coordinate. Only used with valid references *)
let c (a1 : string) : Coord.t = Option.get (Coord.of_a1 a1)

(* Apply edits in order, keeping only the final sheet *)
let sheet_of (edits : (string * string) list) : Sheet.t =
  List.fold_left (fun s (a1, raw) -> fst (Sheet.set s (c a1) raw)) Sheet.empty edits

(* what the grid would show at a1 *)
let shows (s : Sheet.t) (a1 : string) : string =
  Evaluator.value_to_grid_display (Sheet.value s (c a1))

let assert_shows s a1 expected =
  assert_equal ~msg:a1 ~printer:Fun.id expected (shows s a1)

let assert_coords ~msg expected actual =
  assert_equal ~msg ~printer:(fun l -> String.concat "; " l) expected
    (List.map Coord.to_a1 actual)

(* numbers and text are stored as typed *)
let test_numbers_and_text _ =
  let s = sheet_of [ ("B1", "5"); ("A1", "Price") ] in
  assert_shows s "B1" "5";
  assert_shows s "A1" "Price";
  assert_shows s "C1" ""

(* a formula shows its value, and only the edited cell changed *)
let test_formula _ =
  let s = sheet_of [ ("B1", "5") ] in
  let s, changed = Sheet.set s (c "C1") "=B1*2" in
  assert_shows s "C1" "10";
  assert_coords ~msg:"changed" [ "C1" ] changed

(* editing B1 updates C1 and D1, in dependency order *)
let test_chain _ =
  let s = sheet_of [ ("B1", "5"); ("C1", "=B1*2"); ("D1", "=C1+1") ] in
  let s, changed = Sheet.set s (c "B1") "7" in
  assert_shows s "C1" "14";
  assert_shows s "D1" "15";
  assert_coords ~msg:"changed" [ "B1"; "C1"; "D1" ] changed

(* empty and text cells inside a range are skipped *)
let test_range _ =
  let s = sheet_of [ ("B1", "7"); ("B2", "3"); ("B4", "hello"); ("B5", "=SUM(B1:B4)") ] in
  assert_shows s "B5" "10"

(* clearing a referenced cell removes it and updates its dependents *)
let test_clear _ =
  let s = sheet_of [ ("B1", "7"); ("B2", "3"); ("B5", "=SUM(B1:B4)") ] in
  let s, changed = Sheet.set s (c "B2") "" in
  assert_bool "B2 removed" (Option.is_none (Sheet.get s (c "B2")));
  assert_shows s "B5" "7";
  assert_coords ~msg:"changed" [ "B2"; "B5" ] changed

(* errors are values, and they propagate to dependents *)
let test_errors _ =
  let s =
    sheet_of
      [
        ("A1", "Price"); ("B1", "=1/0"); ("B2", "=B1+"); ("B3", "=FOO(1)");
        ("B4", "=A1+1"); ("B5", "=B1*2");
      ]
  in
  assert_shows s "B1" "#DIV/0!";
  assert_shows s "B2" "#PARSE!";
  assert_shows s "B3" "#NAME?";
  assert_shows s "B4" "#VALUE!";
  assert_shows s "B5" "#DIV/0!"

(* a cycle and a cell that reads it are all #CYCLE, and breaking the cycle brings all three back *)
let test_cycle _ =
  let s = sheet_of [ ("E3", "=E1+1"); ("E1", "=E2"); ("E2", "=E1") ] in
  assert_shows s "E1" "#CYCLE!";
  assert_shows s "E2" "#CYCLE!";
  assert_shows s "E3" "#CYCLE!";
  let s, _ = Sheet.set s (c "E2") "3" in
  assert_shows s "E1" "3";
  assert_shows s "E2" "3";
  assert_shows s "E3" "4"

(* D1 reads both a cycle (A1) and an ordinary cell (C1). Editing C1 recalculates D1 without touching the cycle, and D1 must still show #CYCLE, not C1's #DIV/0 *)
let test_cycle_reached_another_way _ =
  let s = sheet_of [ ("A1", "=B1"); ("B1", "=A1"); ("C1", "1"); ("D1", "=C1+A1") ] in
  let s, _ = Sheet.set s (c "C1") "=1/0" in
  assert_shows s "D1" "#CYCLE!"

(* sheets are persistent: the old sheet is unchanged after set *)
let test_persistent _ =
  let s1 = sheet_of [ ("A1", "1"); ("B1", "=A1+1") ] in
  let s2, _ = Sheet.set s1 (c "A1") "10" in
  assert_shows s1 "B1" "2";
  assert_shows s2 "B1" "11"

(* set_many: the last input for a cell wins, and dependents are computed. *)
let test_set_many _ =
  let s, _ =
    Sheet.set_many Sheet.empty [ (c "A1", "1"); (c "B1", "=A1*3"); (c "A1", "2") ]
  in
  assert_shows s "A1" "2";
  assert_shows s "B1" "6"

(* to_raw then of_raw rebuilds the same sheet (save/load). *)
let test_round_trip _ =
  let s = sheet_of [ ("A1", "Price"); ("B1", "7"); ("C1", "=B1*2"); ("E1", "=E1") ] in
  let s' = Sheet.of_raw (Sheet.to_raw s) in
  assert_equal ~msg:"same raw" (Sheet.to_raw s) (Sheet.to_raw s');
  assert_coords ~msg:"no differences" [] (Sheet.diff s s')

(* in_range returns only cells inside the rectangle, in row-major order. *)
let test_in_range _ =
  let s = sheet_of [ ("A1", "1"); ("B2", "2"); ("C3", "3"); ("A2", "4") ] in
  assert_coords ~msg:"A1:B2" [ "A1"; "A2"; "B2" ]
    (List.map fst (Sheet.in_range s (c "B2") (c "A1")))

(* diff reports exactly the cells whose input or value changed (undo/redo). *)
let test_diff _ =
  let s1 = sheet_of [ ("A1", "1"); ("B1", "=A1+1"); ("C1", "x") ] in
  let s2, _ = Sheet.set s1 (c "A1") "5" in
  assert_coords ~msg:"A1 and B1" [ "A1"; "B1" ] (Sheet.diff s1 s2);
  assert_coords ~msg:"same sheet" [] (Sheet.diff s1 s1)

(* ------------------------------ property ------------------------------ *)

(* Random edits on a 3x3 grid, drawing inputs from formulas that create chains, ranges, cycles, errors, and clears *)
let grid = [ "A1"; "B1"; "C1"; "A2"; "B2"; "C2"; "A3"; "B3"; "C3" ]

let inputs =
  [
    "1"; "2"; "x"; ""; "=A1+1"; "=B2*2"; "=C3"; "=SUM(A1:C1)"; "=A1/B1";
    "=-B3"; "=AVG(A1:A3)"; "=C2+A2";
  ]

let gen_edits =
  QCheck.(list_size Gen.(0 -- 30) (pair (oneof_list grid) (oneof_list inputs)))

(* After any sequence of single cell edits, every cell shows the same thing as a sheet built from scratch from the final inputs. This makes incremental recalculation safe *)
let prop_incremental_matches_full =
  QCheck.Test.make ~count:500 ~name:"incremental set matches rebuilding" gen_edits
    (fun edits ->
      let s = sheet_of edits in
      let full = Sheet.of_raw (Sheet.to_raw s) in
      List.for_all (fun a1 -> String.equal (shows s a1) (shows full a1)) grid)

let suite =
  "sheet"
  >::: [
         "numbers and text" >:: test_numbers_and_text;
         "formula" >:: test_formula;
         "chain" >:: test_chain;
         "range" >:: test_range;
         "clear" >:: test_clear;
         "errors" >:: test_errors;
         "cycle" >:: test_cycle;
         "cycle reached another way" >:: test_cycle_reached_another_way;
         "persistent" >:: test_persistent;
         "set_many" >:: test_set_many;
         "round trip" >:: test_round_trip;
         "in_range" >:: test_in_range;
         "diff" >:: test_diff;
         QCheck_ounit.to_ounit2_test prop_incremental_matches_full;
       ]

let () = run_test_tt_main suite