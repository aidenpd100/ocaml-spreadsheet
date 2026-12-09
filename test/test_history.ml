open OUnit2
module H = Camlsheet.History

let cur = H.current
let get = function Some h -> h | None -> assert_failure "expected Some"

let test_create _ =
  let h = H.create 0 in
  assert_equal 0 (cur h);
  assert_bool "no undo" (not (H.can_undo h));
  assert_bool "no redo" (not (H.can_redo h));
  assert_bool "undo is None" (Option.is_none (H.undo h));
  assert_bool "redo is None" (Option.is_none (H.redo h))

let test_undo_redo _ =
  let h = H.push (H.push (H.create 0) 1) 2 in
  let h = get (H.undo h) in
  assert_equal 1 (cur h);
  let h = get (H.undo h) in
  assert_equal 0 (cur h);
  assert_bool "at start" (not (H.can_undo h));
  let h = get (H.redo h) in
  assert_equal 1 (cur h);
  let h = get (H.redo h) in
  assert_equal 2 (cur h);
  assert_bool "at end" (not (H.can_redo h))

let test_push_clears_redo _ =
  let h = H.push (H.create 0) 1 in
  let h = get (H.undo h) in
  let h = H.push h 5 in
  assert_equal 5 (cur h);
  assert_bool "redo gone" (not (H.can_redo h));
  assert_equal 0 (cur (get (H.undo h)))

let test_limit _ =
  let h = H.with_limit 2 (H.create 0) in
  let h = List.fold_left H.push h [ 1; 2; 3; 4 ] in
  let h = get (H.undo h) in
  let h = get (H.undo h) in
  assert_equal 2 (cur h);
  assert_bool "oldest dropped" (not (H.can_undo h))

let test_with_limit_trims _ =
  let h = List.fold_left H.push (H.create 0) [ 1; 2; 3 ] in
  let h = H.with_limit 1 h in
  assert_equal 2 (cur (get (H.undo h)));
  assert_bool "trimmed" (not (H.can_undo (get (H.undo h))))

let prop_undo_push =
  QCheck.Test.make ~count:500 ~name:"undo (push h x) gives back h's state"
    QCheck.(pair (small_list small_int) small_int)
    (fun (xs, x) ->
      let h = List.fold_left H.push (H.create 0) xs in
      match H.undo (H.push h x) with
      | Some h' -> cur h' = cur h
      | None -> false)

let suite =
  "history"
  >::: [
         "create" >:: test_create;
         "undo/redo" >:: test_undo_redo;
         "push clears redo" >:: test_push_clears_redo;
         "limit" >:: test_limit;
         "with_limit trims" >:: test_with_limit_trims;
         QCheck_ounit.to_ounit2_test prop_undo_push;
       ]

let () = run_test_tt_main suite
