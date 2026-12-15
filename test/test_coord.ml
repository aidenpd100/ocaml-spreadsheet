
open OUnit2

(** Helper function to create a valid coordinate. *)
let make_coord row col =
  match Coord.create_coord row col with
  | Some coord -> coord
  | None -> assert_failure "Failed to create coordinate"

(** Tests coordinate creation. *)
let test_create_coord _ =
  assert_bool "Valid coordinate"
    (Option.is_some (Coord.create_coord 2 3));

  assert_bool "Zero indices are valid"
    (Option.is_some (Coord.create_coord 0 0));

  assert_equal None (Coord.create_coord (-1) 0);
  assert_equal None (Coord.create_coord 0 (-1));
  assert_equal None (Coord.create_coord (-1) (-1))

(** Tests row and column getters. *)
let test_getters _ =
  let coord = make_coord 4 7 in
  assert_equal 4 (Coord.get_row coord);
  assert_equal 7 (Coord.get_col coord)

(** Tests valid spreadsheet references. *)
let test_of_a1_valid _ =
  let cases = [
    ("A1", 0, 0);
    ("B3", 2, 1);
    ("Z1", 0, 25);
    ("AA1", 0, 26);
    ("AB5", 4, 27);
    ("AZ1", 0, 51);
    ("BA1", 0, 52);
    ("ZZ1", 0, 701);
    ("AAA1", 0, 702);
    ("a1", 0, 0);
    ("aa10", 9, 26)
  ] in

  List.iter (fun (reference, row, col) ->
    match Coord.of_a1 reference with
    | Some coord ->
        assert_equal ~msg:reference row (Coord.get_row coord);
        assert_equal ~msg:reference col (Coord.get_col coord)
    | None ->
        assert_failure ("Invalid reference: " ^ reference)
  ) cases

(** Tests invalid spreadsheet references. *)
let test_of_a1_invalid _ =
  let cases = [
    "";
    "A";
    "1";
    "A0";
    "A01";
    "A-1";
    "1A";
    "A1B";
    "A 1";
    "@1";
    "A1.5"
  ] in

  List.iter (fun reference ->
    assert_equal ~msg:reference None (Coord.of_a1 reference)
  ) cases

(** Tests conversion to spreadsheet notation. *)
let test_to_a1 _ =
  let cases = [
    (0, 0, "A1");
    (2, 1, "B3");
    (0, 25, "Z1");
    (0, 26, "AA1");
    (4, 27, "AB5");
    (0, 51, "AZ1");
    (0, 52, "BA1");
    (0, 701, "ZZ1");
    (0, 702, "AAA1")
  ] in

  List.iter (fun (row, col, expected) ->
    let coord = make_coord row col in
    assert_equal ~printer:(fun s -> s)
      expected (Coord.to_a1 coord)
  ) cases

(** Tests round-trip coordinate conversion. *)
let test_round_trip _ =
  let cases = [
    "A1"; "B5"; "Z10"; "AA20"; "ZZ100"; "AAA1"
  ] in

  List.iter (fun reference ->
    match Coord.of_a1 reference with
    | Some coord ->
        assert_equal reference (Coord.to_a1 coord)
    | None ->
        assert_failure ("Failed to parse " ^ reference)
  ) cases

(** Tests a rectangular range. *)
let test_range _ =
  let start_coord = make_coord 0 0 in
  let end_coord = make_coord 1 2 in

  let actual =
    Coord.range start_coord end_coord
    |> List.map Coord.to_a1
  in

  assert_equal
    ["A1"; "B1"; "C1"; "A2"; "B2"; "C2"]
    actual

(** Tests a range containing one cell. *)
let test_single_cell_range _ =
  let coord = make_coord 0 0 in

  assert_equal ["A1"]
    (List.map Coord.to_a1 (Coord.range coord coord))

(** Tests a range with reversed endpoints. *)
let test_reversed_range _ =
  let start_coord = make_coord 1 1 in
  let end_coord = make_coord 0 0 in

  assert_equal
    ["A1"; "B1"; "A2"; "B2"]
    (List.map Coord.to_a1
      (Coord.range start_coord end_coord))

(** Tests a range spanning multiple-letter columns. *)
let test_multi_letter_range _ =
  let start_coord = make_coord 0 25 in
  let end_coord = make_coord 0 27 in

  assert_equal
    ["Z1"; "AA1"; "AB1"]
    (List.map Coord.to_a1
      (Coord.range start_coord end_coord))

let suite =
  "Coord Tests" >::: [
    "create_coord" >:: test_create_coord;
    "getters" >:: test_getters;
    "of_a1_valid" >:: test_of_a1_valid;
    "of_a1_invalid" >:: test_of_a1_invalid;
    "to_a1" >:: test_to_a1;
    "round_trip" >:: test_round_trip;
    "range" >:: test_range;
    "single_cell_range" >:: test_single_cell_range;
    "reversed_range" >:: test_reversed_range;
    "multi_letter_range" >:: test_multi_letter_range
  ]

let () = run_test_tt_main suite
