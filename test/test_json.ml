(*Need to create test for the following functions
cell_to_json:
  - I need to test that that the function correctly converts a cell to a json

json_to_cell
  - I need to test that given a a json with valid raw and coord fields, the function returns a (coord, raw) tuple and the message (Ok, Erorr)
  - I need to test that given a json with missing raw or coord fields, the function returns an error message
  - I need to test that given a json with raw or coord fields that are not strings, the function returns an error message
  - I need to test that given a json that is not an object, the function returns an error message

changed_to_json
  - I need to test the functiona ability to take a list of affected coordinates and return a json list of the cells with their current values and create the json 
  - I need to test that the functio correctly handles cleared cells and returns a json object with empty values for those cells
      - As an aside the frontend will take a json to update the frontend and will use the empty cells json to clear cells
  - I need to test that the function correctly handles a mix of updated cells and cleared cells (basic implementation)

raw_of_json
  - I need to test that given a valid json object the function is able to extract the "raw" information from the json
  - I need to test that if the function isn't given a valid json is returns an error
  - I need to test that if "raw" isn't a string an error is returned
  - I need to test that if "raw" is missing then an error is returned 
*)

open OUnit2

module Sheet = Camlsheet.Sheet

(* Creates a coordinate from an A1 reference. *)
let make_coord reference =
  Option.get (Coord.of_a1 reference)

(* Checks whether a result contains an error. *)
let assert_error result =
  match result with
  | Error _ -> ()
  | Ok _ -> assert_failure "Expected an error"

(* Creates a JSON object representing a cell. *)
let make_cell_json coord raw value cell_type =
  `Assoc [
    ("coord", `String coord);
    ("raw", `String raw);
    ("value", `String value);
    ("type", `String cell_type)
  ]

module Cell_to_json_tests = struct

  (* Reusable helper for converting a cell to JSON. *)
  let cell_test reference raw expected _ =
    let coord = make_coord reference in
    let sheet = Sheet.of_raw [(coord, raw)] in
    let cell = Option.get (Sheet.get sheet coord) in

    let actual = Json.cell_to_json coord cell in

    assert_equal
      ~printer:Yojson.Safe.to_string
      expected actual

  let suite = "cell_to_json" >::: [
    "number_cell" >:: cell_test
      "A1" "10"
      (make_cell_json "A1" "10" "10" "number");

    "text_cell" >:: cell_test
      "B1" "Hello"
      (make_cell_json "B1" "Hello" "Hello" "string");

    "formula_cell" >:: cell_test
      "C1" "=2+3"
      (make_cell_json "C1" "=2+3" "5" "number")
  ]

end

module Json_to_cell_tests = struct

  (* Reusable helper for valid JSON inputs. *)
  let valid_json_test json reference raw _ =
    let expected = Ok (make_coord reference, raw) in
    let actual = Json.json_to_cell json in

    assert_equal expected actual

  (* Reusable helper for invalid JSON inputs. *)
  let invalid_json_test json _ =
    assert_error (Json.json_to_cell json)

  let suite = "json_to_cell" >::: [
    "valid_json" >:: valid_json_test
      (`Assoc [
        ("coord", `String "A1");
        ("raw", `String "Hello")
      ])
      "A1" "Hello";

    "valid_formula" >:: valid_json_test
      (`Assoc [
        ("coord", `String "B1");
        ("raw", `String "=2+3")
      ])
      "B1" "=2+3";

    "empty_raw" >:: valid_json_test
      (`Assoc [
        ("coord", `String "A1");
        ("raw", `String "")
      ])
      "A1" "";

    "invalid_coordinate" >:: invalid_json_test
      (`Assoc [
        ("coord", `String "A0");
        ("raw", `String "Hello")
      ]);

    "missing_raw" >:: invalid_json_test
      (`Assoc [
        ("coord", `String "A1")
      ]);

    "missing_coord" >:: invalid_json_test
      (`Assoc [
        ("raw", `String "Hello")
      ]);

    "missing_both_fields" >:: invalid_json_test
      (`Assoc []);

    "raw_not_string" >:: invalid_json_test
      (`Assoc [
        ("coord", `String "A1");
        ("raw", `Int 10)
      ]);

    "coord_not_string" >:: invalid_json_test
      (`Assoc [
        ("coord", `Int 10);
        ("raw", `String "Hello")
      ]);

    "not_json_object" >:: invalid_json_test
      (`List [])
  ]

end

module Changed_to_json_tests = struct

  (* Tests converting a single affected cell to JSON. *)
  let single_cell_test _ =
    let coord = make_coord "A1" in
    let sheet = Sheet.of_raw [(coord, "10")] in

    let expected = `List [
      make_cell_json "A1" "10" "10" "number"
    ] in

    let actual = Json.changed_to_json sheet [coord] in

    assert_equal
      ~printer:Yojson.Safe.to_string
      expected actual

  (* Tests converting multiple affected cells to JSON. *)
  let multiple_cells_test _ =
    let a1 = make_coord "A1" in
    let b1 = make_coord "B1" in

    let sheet = Sheet.of_raw [
      (a1, "10");
      (b1, "20")
    ] in

    let expected = `List [
      make_cell_json "A1" "10" "10" "number";
      make_cell_json "B1" "20" "20" "number"
    ] in

    let actual = Json.changed_to_json sheet [a1; b1] in

    assert_equal
      ~printer:Yojson.Safe.to_string
      expected actual

  (* Tests converting a cleared cell to JSON. *)
  let cleared_cell_test _ =
    let coord = make_coord "A1" in
    let sheet = Sheet.of_raw [(coord, "Hello")] in

    let updated_sheet, affected_coords =
      Sheet.set sheet coord ""
    in

    let expected = `List [
      make_cell_json "A1" "" "" "empty"
    ] in

    let actual =
      Json.changed_to_json updated_sheet affected_coords
    in

    assert_equal
      ~printer:Yojson.Safe.to_string
      expected actual

  (* Tests a mixture of populated and cleared cells. *)
  let mixed_cells_test _ =
    let a1 = make_coord "A1" in
    let b1 = make_coord "B1" in

    let sheet = Sheet.of_raw [
      (a1, "10");
      (b1, "Hello")
    ] in

    let updated_sheet, _ =
      Sheet.set sheet b1 ""
    in

    let expected = `List [
      make_cell_json "A1" "10" "10" "number";
      make_cell_json "B1" "" "" "empty"
    ] in

    let actual =
      Json.changed_to_json updated_sheet [a1; b1]
    in

    assert_equal
      ~printer:Yojson.Safe.to_string
      expected actual

  (* Tests an empty list of affected coordinates. *)
  let empty_coords_test _ =
    let coord = make_coord "A1" in
    let sheet = Sheet.of_raw [(coord, "10")] in

    let expected = `List [] in
    let actual = Json.changed_to_json sheet [] in

    assert_equal expected actual

  (* Tests that unaffected cells are excluded. *)
  let unaffected_cells_test _ =
    let a1 = make_coord "A1" in
    let b1 = make_coord "B1" in

    let sheet = Sheet.of_raw [
      (a1, "10");
      (b1, "20")
    ] in

    let expected = `List [
      make_cell_json "A1" "10" "10" "number"
    ] in

    let actual = Json.changed_to_json sheet [a1] in

    assert_equal
      ~printer:Yojson.Safe.to_string
      expected actual

  (* Tests that dependent formula cells have updated values. *)
  let dependent_cell_test _ =
    let a1 = make_coord "A1" in
    let b1 = make_coord "B1" in

    let sheet = Sheet.of_raw [
      (a1, "10");
      (b1, "=A1*2")
    ] in

    let updated_sheet, _ =
      Sheet.set sheet a1 "20"
    in

    let expected = `List [
      make_cell_json "A1" "20" "20" "number";
      make_cell_json "B1" "=A1*2" "40" "number"
    ] in

    let actual =
      Json.changed_to_json updated_sheet [a1; b1]
    in

    assert_equal
      ~printer:Yojson.Safe.to_string
      expected actual

  let suite = "changed_to_json" >::: [
    "single_cell" >:: single_cell_test;
    "multiple_cells" >:: multiple_cells_test;
    "cleared_cell" >:: cleared_cell_test;
    "mixed_cells" >:: mixed_cells_test;
    "empty_coords" >:: empty_coords_test;
    "unaffected_cells" >:: unaffected_cells_test;
    "dependent_cell" >:: dependent_cell_test
  ]

end

module Raw_of_json_tests = struct

  (* Reusable helper for valid JSON inputs. *)
  let valid_json_test json expected _ =
    let actual = Json.raw_of_json json in
    assert_equal (Ok expected) actual

  (* Reusable helper for invalid JSON inputs. *)
  let invalid_json_test json _ =
    assert_error (Json.raw_of_json json)

  let suite = "raw_of_json" >::: [
    "valid_raw" >:: valid_json_test
      (`Assoc [
        ("raw", `String "Hello")
      ])
      "Hello";

    "empty_raw" >:: valid_json_test
      (`Assoc [
        ("raw", `String "")
      ])
      "";

    "formula_raw" >:: valid_json_test
      (`Assoc [
        ("raw", `String "=A1*2")
      ])
      "=A1*2";

    "additional_fields" >:: valid_json_test
      (`Assoc [
        ("coord", `String "A1");
        ("raw", `String "Hello")
      ])
      "Hello";

    "missing_raw" >:: invalid_json_test
      (`Assoc []);

    "raw_not_string" >:: invalid_json_test
      (`Assoc [
        ("raw", `Int 10)
      ]);

    "raw_is_null" >:: invalid_json_test
      (`Assoc [
        ("raw", `Null)
      ]);

    "not_json_object" >:: invalid_json_test
      (`List [])
  ]

end

let suite = "JSON Tests" >::: [
  Cell_to_json_tests.suite;
  Json_to_cell_tests.suite;
  Changed_to_json_tests.suite;
  Raw_of_json_tests.suite
]

let () = run_test_tt_main suite