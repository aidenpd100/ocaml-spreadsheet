(*sheet_to_json
  - I need to test that given a sheet the function is able to convert the sheet to a json

json_to_sheet
  - Given a valid json object the function should be able to conver the json to a sheet
  - Given a list of cells where you get an invalid (coord, raw) tuple an error message is returned (based on the function called)
  - Given a list of cells that is not a json array, an error message should be returned
  - Given a json where the cells field is missing, and error message should be returned

save_sheet
  - The function should be able to take a filepath and sheet and turn it into a json and then save the json
    I need to figure out how I plan on loading on the frontend
  - It should return an error if the function is unable to save the speadsheet (I assume that will happen based on the errors from the functions that end up getting called)

load_sheet
  - Test that the function, given a filepath is able to turn a json array into a sheet
  - It should return an error if there is some issue with one of the functions that gets called to make the json into a sheet
  - Test that if given a malformed json file that an error is returned say that the json is invalid 
*)

open OUnit2

module Sheet = Camlsheet.Sheet

(* Creates a coordinate from an A1 reference. *)
let make_coord reference =
  Option.get (Coord.of_a1 reference)

(* Creates a sample spreadsheet for testing. *)
let make_sheet () =
  Sheet.of_raw [
    (make_coord "A1", "10");
    (make_coord "B1", "=A1*2");
    (make_coord "C1", "Hello")
  ]

(* Creates a temporary file and removes it after testing. *)
let with_temp_file f =
  let path = Filename.temp_file "camlsheet_test_" ".json" in
  Fun.protect
    ~finally:(fun () ->
      if Sys.file_exists path then Sys.remove path)
    (fun () -> f path)

(* Checks whether a result contains an error. *)
let assert_error result =
  match result with
  | Error _ -> ()
  | Ok _ -> assert_failure "Expected an error"

module Sheet_to_json_tests = struct

  (* Tests converting a populated spreadsheet to JSON. *)
  let valid_sheet_test _ =
    let sheet = make_sheet () in

    let expected = `Assoc [
      ("cells", `List [
        `Assoc [
          ("coord", `String "A1");
          ("raw", `String "10")
        ];
        `Assoc [
          ("coord", `String "B1");
          ("raw", `String "=A1*2")
        ];
        `Assoc [
          ("coord", `String "C1");
          ("raw", `String "Hello")
        ]
      ])
    ] in

    let actual = Persistence.sheet_to_json sheet in
    assert_equal expected actual

  (* Tests converting an empty spreadsheet to JSON. *)
  let empty_sheet_test _ =
    let expected = `Assoc [
      ("cells", `List [])
    ] in

    let actual = Persistence.sheet_to_json Sheet.empty in
    assert_equal expected actual

  let suite = "sheet_to_json" >::: [
    "valid_sheet" >:: valid_sheet_test;
    "empty_sheet" >:: empty_sheet_test
  ]

end

module Json_to_sheet_tests = struct

  (* Tests converting valid JSON to a spreadsheet. *)
  let valid_json_test _ =
    let json = `Assoc [
      ("cells", `List [
        `Assoc [
          ("coord", `String "A1");
          ("raw", `String "10")
        ];
        `Assoc [
          ("coord", `String "B1");
          ("raw", `String "=A1*2")
        ]
      ])
    ] in

    let expected = [
      (make_coord "A1", "10");
      (make_coord "B1", "=A1*2")
    ] in

    match Persistence.json_to_sheet json with
    | Ok sheet ->
        assert_equal expected (Sheet.to_raw sheet)
    | Error msg ->
        assert_failure msg

  (* Tests converting an empty JSON cells array to a sheet. *)
  let empty_sheet_test _ =
    let json = `Assoc [
      ("cells", `List [])
    ] in

    match Persistence.json_to_sheet json with
    | Ok sheet ->
        assert_equal [] (Sheet.to_raw sheet)
    | Error msg ->
        assert_failure msg

  (* Reusable helper for invalid JSON inputs. *)
  let invalid_json_test json expected _ =
    match Persistence.json_to_sheet json with
    | Error msg ->
        assert_equal
          ~printer:(fun s -> s)
          expected msg
    | Ok _ ->
        assert_failure "Expected an error"

  let suite = "json_to_sheet" >::: [
    "valid_json" >:: valid_json_test;

    "empty_sheet" >:: empty_sheet_test;

    "invalid_coordinate" >:: invalid_json_test
      (`Assoc [
        ("cells", `List [
          `Assoc [
            ("coord", `String "A0");
            ("raw", `String "10")
          ]
        ])
      ])
      "Invalid cell coordinate.";

    "invalid_cell" >:: invalid_json_test
      (`Assoc [
        ("cells", `List [
          `Assoc [
            ("coord", `String "A1")
          ]
        ])
      ])
      "Missing 'raw' field in JSON object.";

    "cells_not_array" >:: invalid_json_test
      (`Assoc [
        ("cells", `String "Hello")
      ])
      "The 'cells' field must be a JSON array.";

    "missing_cells" >:: invalid_json_test
      (`Assoc [])
      "Missing 'cells' field in JSON object.";

    "not_json_object" >:: invalid_json_test
      (`List [])
      "Expected a JSON object."
  ]

end

module Save_sheet_tests = struct

  (* Tests successfully saving a spreadsheet to a JSON file. *)
  let valid_save_test _ =
    with_temp_file (fun path ->
      let sheet = make_sheet () in

      let result = Persistence.save_sheet path sheet in

      assert_equal (Ok ()) result;

      let expected = Persistence.sheet_to_json sheet in
      let actual = Yojson.Safe.from_file path in

      assert_equal expected actual
    )

  (* Tests saving a spreadsheet to an invalid file path. *)
  let invalid_path_test _ =
    with_temp_file (fun path ->
      let sheet = make_sheet () in

      let invalid_path =
        Filename.concat path "spreadsheet.json"
      in

      let result =
        Persistence.save_sheet invalid_path sheet
      in

      assert_error result
    )

  let suite = "save_sheet" >::: [
    "valid_save" >:: valid_save_test;
    "invalid_path" >:: invalid_path_test
  ]

end

module Load_sheet_tests = struct

  (* Tests successfully loading a spreadsheet from JSON. *)
  let valid_load_test _ =
    with_temp_file (fun path ->

      let json = `Assoc [
        ("cells", `List [
          `Assoc [
            ("coord", `String "A1");
            ("raw", `String "10")
          ];
          `Assoc [
            ("coord", `String "B1");
            ("raw", `String "=A1*2")
          ]
        ])
      ] in

      Yojson.Safe.to_file path json;

      let expected = [
        (make_coord "A1", "10");
        (make_coord "B1", "=A1*2")
      ] in

      match Persistence.load_sheet path with
      | Ok sheet ->
          assert_equal expected (Sheet.to_raw sheet)
      | Error msg ->
          assert_failure msg
    )

  (* Tests loading valid JSON with an invalid sheet structure. *)
  let invalid_structure_test _ =
    with_temp_file (fun path ->

      let json = `Assoc [] in
      Yojson.Safe.to_file path json;

      match Persistence.load_sheet path with
      | Error msg ->
          assert_equal
            ~printer:(fun s -> s)
            "Missing 'cells' field in JSON object."
            msg
      | Ok _ ->
          assert_failure "Expected an error"
    )

  (* Tests loading a file that does not exist. *)
  let nonexistent_file_test _ =
    with_temp_file (fun path ->

      Sys.remove path;

      let result = Persistence.load_sheet path in
      assert_error result
    )

  (* Tests loading a file containing malformed JSON. *)
  let malformed_json_test _ =
    with_temp_file (fun path ->

      let channel = open_out path in

      Fun.protect
        ~finally:(fun () -> close_out channel)
        (fun () -> output_string channel "{invalid json");

      match Persistence.load_sheet path with
      | Error msg ->
          assert_bool
            "Expected an invalid JSON error"
            (String.starts_with
              ~prefix:"Invalid JSON:"
              msg)
      | Ok _ ->
          assert_failure "Expected an error"
    )

  let suite = "load_sheet" >::: [
    "valid_load" >:: valid_load_test;
    "invalid_structure" >:: invalid_structure_test;
    "nonexistent_file" >:: nonexistent_file_test;
    "malformed_json" >:: malformed_json_test
  ]

end

module Round_trip_tests = struct

  (* Tests saving and loading the same spreadsheet. *)
  let save_and_load_test _ =
    with_temp_file (fun path ->

      let original = make_sheet () in

      assert_equal
        (Ok ())
        (Persistence.save_sheet path original);

      match Persistence.load_sheet path with
      | Ok restored ->
          assert_equal
            (Sheet.to_raw original)
            (Sheet.to_raw restored)
      | Error msg ->
          assert_failure msg
    )

  let suite = "round_trip" >::: [
    "save_and_load" >:: save_and_load_test
  ]

end

let suite = "Persistence Tests" >::: [
  Sheet_to_json_tests.suite;
  Json_to_sheet_tests.suite;
  Save_sheet_tests.suite;
  Load_sheet_tests.suite;
  Round_trip_tests.suite
]

let () = run_test_tt_main suite