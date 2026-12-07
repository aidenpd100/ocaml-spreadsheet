open OUnit2

module Coord_tests = struct

  let of_a1_test _ =
    (* helper - turns a1 form into coord & puts coord row & col as ints in a (int * int) option *)
    let row_col s = Option.map (fun x -> (Coord.get_row x, Coord.get_col x)) (Coord.of_a1 s) in
    (* valid *)
    assert_equal (Some (0, 0)) (row_col "A1");
    assert_equal (Some (0, 26)) (row_col "AA1");     (* first double letter *)
    assert_equal (Some (11, 0)) (row_col "A12");     (* multi-digit row *)
    assert_equal (Some (0, 0)) (row_col "a1");       (* lowercase *)
    (* invalid *)
    assert_equal None (row_col "A0");      (* rows start at 1 *)
    assert_equal None (row_col "A-1");     (* negative row *)
    assert_equal None (row_col "1A");      (* digits before letters *)
    assert_equal None (row_col "A");       (* no row *)
    assert_equal None (row_col "12");      (* no column *)
    assert_equal None (row_col "A1B");     (* junk after the row *)
    assert_equal None (row_col "")         (* empty *)

  let to_a1_test _ =
    (* helper - creates a coord out of row & col ints & converts to a1 form *)
    let a1_of row col = Coord.to_a1 (Option.get (Coord.create_coord row col)) in
    assert_equal "A1" (a1_of 0 0);
    assert_equal "AA1" (a1_of 0 26);
    assert_equal "A12" (a1_of 11 0)

  let create_coord_test _ =
    assert_bool "0,0 should be valid" (Option.is_some (Coord.create_coord 0 0));
    assert_equal None (Coord.create_coord (-1) 0);    (* negative row *)
    assert_equal None (Coord.create_coord 0 (-1))     (* negative col *)

  let range_test _ =
    (* Range shoud be the coord form of [A1; A2; B1; B2] which is 4 cells *)
    let c s = Option.get (Coord.of_a1 s) in
    assert_equal 4 (List.length (Coord.range (c "A1") (c "B2")))

  let series = "Coord tests" >::: [
    "of_a1" >:: of_a1_test;
    "to_a1" >:: to_a1_test;
    "create_coord" >:: create_coord_test;
    "range_test" >:: range_test
  ]

  let () = run_test_tt_main series
end