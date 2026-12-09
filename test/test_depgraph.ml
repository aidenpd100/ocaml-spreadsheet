(* Tests for the Depgraph library.

   Three groups:
   1. Edges:        set_deps / remove / deps / dependents / keys / edges keep
                    the forward and reverse maps correct.
   2. recalc_plan:  hand-built graphs (chains, diamonds, cycles) where we know
                    exactly what the plan should be.
   3. Properties:   QCheck generates hundreds of random graphs and checks
                    rules that must hold for every graph, to catch cases the
                    hand-written tests didn't think of.

   Throughout, "X depends on Y" means X reads Y, like a cell formula =Y. *)

open OUnit2

(* Use string keys for tests so they read like spreadsheet cells. String satisfies Depgraph.Key since it has [compare] *)
module G = Depgraph.Make (String)

(* Build a graph from (key, its dependencies) pairs, applied left to right.
   [graph_of [("C1", ["B1"])]] means C1 depends on B1. *)
let graph_of (edits : (string * string list) list) : G.t =
  List.fold_left (fun g (k, ds) -> G.set_deps g k ds) G.empty edits

let assert_list ~msg expected actual =
  assert_equal ~msg
    ~printer:(fun l -> "[" ^ String.concat "; " l ^ "]")
    expected actual

(* Position of [x] in [l]; fails the test if [x] is missing. Used when several
   orders are valid and only checking relative positions. *)
let index_of l x =
  let rec go i = function
    | [] -> assert_failure (x ^ " missing from order")
    | y :: rest -> if String.equal x y then i else go (i + 1) rest
  in
  go 0 l

(* ============================== 1. Edges ============================== *)

(* An empty graph has no edges in either direction, and looking up a key that was never added returns [] *)
let test_empty _ =
  assert_list ~msg:"deps" [] (G.deps G.empty "A1");
  assert_list ~msg:"dependents" [] (G.dependents G.empty "A1");
  assert_list ~msg:"keys" [] (G.keys G.empty)

(* One edit records the edge in both maps: C1's deps (forward) and A1's and
   B1's dependents (reverse), and results come back sorted *)
let test_set_deps _ =
  let g = graph_of [ ("C1", [ "B1"; "A1" ]) ] in
  assert_list ~msg:"deps sorted" [ "A1"; "B1" ] (G.deps g "C1");
  assert_list ~msg:"reverse A1" [ "C1" ] (G.dependents g "A1");
  assert_list ~msg:"reverse B1" [ "C1" ] (G.dependents g "B1");
  assert_list ~msg:"keys" [ "A1"; "B1"; "C1" ] (G.keys g);
  assert_equal ~msg:"edges" [ ("C1", "A1"); ("C1", "B1") ] (G.edges g)

(* Editing C1 again replaces dependencies instead of adding to them.
   This is like a user changing =A1+B1 to =B1+D1: A1 must forget C1, D1 must
   learn about it, and B1 (in both) keeps it. A1 has no edges left, so it
   should disappear from [keys] *)
let test_set_deps_replaces _ =
  let g = graph_of [ ("C1", [ "A1"; "B1" ]); ("C1", [ "B1"; "D1" ]) ] in
  assert_list ~msg:"new deps" [ "B1"; "D1" ] (G.deps g "C1");
  assert_list ~msg:"A1 no longer has C1 as a dependent" [] (G.dependents g "A1");
  assert_list ~msg:"kept" [ "C1" ] (G.dependents g "B1");
  assert_list ~msg:"added" [ "C1" ] (G.dependents g "D1");
  assert_list ~msg:"A1 dropped from keys" [ "B1"; "C1"; "D1" ] (G.keys g)

(* A formula like =A1+A1+A1 reads A1 three times but is one edge. *)
let test_duplicates _ =
  let g = graph_of [ ("C1", [ "A1"; "A1"; "A1" ]) ] in
  assert_list ~msg:"one edge" [ "A1" ] (G.deps g "C1")

(* Clearing B1 removes B1's own dependencies (B1 -> A1), but C1 still
   refers to B1 in its formula, so the C1 -> B1 edge must stay. That edge is
   how C1 gets recalculated when B1 is cleared *)
let test_remove _ =
  let g = graph_of [ ("B1", [ "A1" ]); ("C1", [ "B1" ]) ] in
  let g = G.remove g "B1" in
  assert_list ~msg:"B1 has no deps" [] (G.deps g "B1");
  assert_list ~msg:"A1 lost its dependent" [] (G.dependents g "A1");
  assert_list ~msg:"C1 still depends on B1" [ "C1" ] (G.dependents g "B1")

(* Graphs are immutable: making g2 from g1 leaves g1 the same (undo relies on this) *)
let test_persistent _ =
  let g1 = graph_of [ ("B1", [ "A1" ]) ] in
  let _g2 = G.set_deps g1 "B1" [ "Z9" ] in
  assert_list ~msg:"old graph unchanged" [ "A1" ] (G.deps g1 "B1")

(* =========================== 2. recalc_plan =========================== *)

(* Changing a cell nothing refers to (e.g. typing a number into an empty
   cell) still recomputes that one cell. *)
let test_plan_unknown_key _ =
  let p = G.recalc_plan G.empty "A1" in
  assert_list ~msg:"order" [ "A1" ] p.order;
  assert_list ~msg:"in_cycle" [] p.in_cycle

(* Chain from §2.4: B1 = A1*2, C1 = B1+1. Changing A1 updates all three in
   order; changing B1 skips A1, since A1 doesn't read B1. *)
let test_plan_chain _ =
  let g = graph_of [ ("B1", [ "A1" ]); ("C1", [ "B1" ]) ] in
  assert_list ~msg:"from A1" [ "A1"; "B1"; "C1" ] (G.recalc_plan g "A1").order;
  assert_list ~msg:"from B1" [ "B1"; "C1" ] (G.recalc_plan g "B1").order;
  assert_list ~msg:"from C1" [ "C1" ] (G.recalc_plan g "C1").order

(* Diamond: B and C read A; D reads both B and C. D must appear once and
   after both. B and C may come in either order, so we only check that A is
   first and D is last. *)
let test_plan_diamond _ =
  let g = graph_of [ ("B", [ "A" ]); ("C", [ "A" ]); ("D", [ "B"; "C" ]) ] in
  let p = G.recalc_plan g "A" in
  assert_equal ~msg:"all four" 4 (List.length p.order);
  assert_list ~msg:"no cycle" [] p.in_cycle;
  assert_equal ~msg:"A first" 0 (index_of p.order "A");
  assert_equal ~msg:"D last" 3 (index_of p.order "D")

(* Incremental recalculation: cells that don't depend on the change (X1, Y1)
   are left out of the plan entirely. *)
let test_plan_ignores_unrelated _ =
  let g = graph_of [ ("B1", [ "A1" ]); ("Y1", [ "X1" ]) ] in
  assert_list ~msg:"X1, Y1 untouched" [ "A1"; "B1" ] (G.recalc_plan g "A1").order

(* A1 = A1 + 1 is the smallest cycle. It can't be ordered, so it goes in
   in_cycle (the sheet will show #CYCLE). *)
let test_self_loop _ =
  let g = graph_of [ ("A1", [ "A1" ]) ] in
  let p = G.recalc_plan g "A1" in
  assert_list ~msg:"order" [] p.order;
  assert_list ~msg:"in_cycle" [ "A1" ] p.in_cycle

(* §2.7: E1 = E2 and E2 = E1 form a cycle; E3 = E1+1 is not in the cycle
   but depends on it, so it can't be computed either. All three are in
   in_cycle. *)
let test_cycle_and_downstream _ =
  let g = graph_of [ ("E1", [ "E2" ]); ("E2", [ "E1" ]); ("E3", [ "E1" ]) ] in
  let p = G.recalc_plan g "E2" in
  assert_list ~msg:"order" [] p.order;
  assert_list ~msg:"in_cycle" [ "E1"; "E2" ; "E3" ] p.in_cycle

(* A cycle downstream of a normal cell doesn't block that cell: A is changed
   and computed normally, while B and C (a cycle that reads A) are
   reported. *)
let test_cycle_after_ok_key _ =
  let g = graph_of [ ("B", [ "A"; "C" ]); ("C", [ "B" ]) ] in
  let p = G.recalc_plan g "A" in
  assert_list ~msg:"A still computed" [ "A" ] p.order;
  assert_list ~msg:"cycle" [ "B"; "C" ] p.in_cycle

(* §2.7 continued: the user changes E2 to the number 3, which has no
   dependencies. The cycle is gone, so E2, then E1, then E3 recalculate
   normally. *)
let test_break_cycle _ =
  let g = graph_of [ ("E1", [ "E2" ]); ("E2", [ "E1" ]); ("E3", [ "E1" ]) ] in
  let g = G.set_deps g "E2" [] in
  let p = G.recalc_plan g "E2" in
  assert_list ~msg:"order" [ "E2"; "E1"; "E3" ] p.order;
  assert_list ~msg:"in_cycle" [] p.in_cycle

(* Several cells change at once (loading a file): C reads both A and B, so
   it is recomputed once, after both, not once per changed cell. *)
let test_plan_many _ =
  let g = graph_of [ ("C", [ "A"; "B" ]) ] in
  let p = G.recalc_plan_many g [ "A"; "B" ] in
  assert_equal ~msg:"three keys" 3 (List.length p.order);
  assert_equal ~msg:"C last" 2 (index_of p.order "C")

(* A 100,000-cell chain (1 reads 0, 2 reads 1, ...). The DFS and Kahn's loop
   use explicit lists instead of deep recursion, so this must finish without
   a stack overflow. *)
let test_long_chain _ =
  let n = 100_000 in
  let g =
    List.fold_left
      (fun g i -> G.set_deps g (string_of_int i) [ string_of_int (i - 1) ])
      G.empty
      (List.init (n - 1) (fun i -> i + 1))
  in
  let p = G.recalc_plan g "0" in
  assert_equal ~msg:"all keys" n (List.length p.order)

(* ============================ 3. Properties ============================ *)

(* Random graphs use int keys 0..7. With so few keys, random edits often
   produce cycles, diamonds, self-loops and repeated edits to the same key. *)
module IG = Depgraph.Make (Int)
module IS = Set.Make (Int)

(* A random sequence of up to 25 edits, each "key k now depends on these
   0-3 keys". *)
let gen_edits =
  QCheck.(
    list_of_size Gen.(0 -- 25)
      (pair (int_bound 7) (list_of_size Gen.(0 -- 3) (int_bound 7))))

let build edits = List.fold_left (fun g (k, ds) -> IG.set_deps g k ds) IG.empty edits
let all_keys = List.init 8 Fun.id

(* The graph invariant: a depends on b exactly when b lists a as a
   dependent. If set_deps ever forgot to update one of the two maps, this
   would fail. *)
let prop_invariant =
  QCheck.Test.make ~count:1000 ~name:"forward and reverse maps agree" gen_edits
    (fun edits ->
      let g = build edits in
      List.for_all
        (fun a ->
          List.for_all (fun b -> List.mem a (IG.dependents g b)) (IG.deps g a)
          && List.for_all (fun b -> List.mem a (IG.deps g b)) (IG.dependents g a))
        all_keys)

(* For each key, deps must equal whatever the last edit to that key said
   (deduplicated and sorted), no matter how many times it was edited. *)
let prop_last_write_wins =
  QCheck.Test.make ~count:1000 ~name:"deps reflect the latest set_deps" gen_edits
    (fun edits ->
      let g = build edits in
      List.for_all
        (fun k ->
          let expected =
            match List.find_opt (fun (k', _) -> k' = k) (List.rev edits) with
            | None -> []
            | Some (_, ds) -> List.sort_uniq Int.compare ds
          in
          expected = IG.deps g k)
        all_keys)

(* The main correctness check for recalc_plan, on a random graph and random
   starting key:
   - same_set: the plan contains exactly the keys reachable from the start
     (computed here with a simple, separate search), so nothing affected is
     missed and nothing unaffected is included.
   - no_dups:  each of those keys appears once, in order or in_cycle.
   - topo:     in order, every key comes after each of its dependencies that
     are also in order, and no key in order depends on a key in in_cycle. *)
let prop_plan =
  QCheck.Test.make ~count:1000 ~name:"recalc_plan is a valid partial order"
    QCheck.(pair gen_edits (int_bound 7))
    (fun (edits, start) ->
      let g = build edits in
      let rec reach seen = function
        | [] -> seen
        | k :: rest ->
            if IS.mem k seen then reach seen rest
            else reach (IS.add k seen) (IG.dependents g k @ rest)
      in
      let expected = reach IS.empty [ start ] in
      let { IG.order; in_cycle } = IG.recalc_plan g start in
      let both = order @ in_cycle in
      let no_dups = List.length both = IS.cardinal (IS.of_list both) in
      let same_set = IS.equal expected (IS.of_list both) in
      let pos = List.mapi (fun i k -> (k, i)) order in
      let topo =
        List.for_all
          (fun k ->
            List.for_all
              (fun d ->
                match List.assoc_opt d pos with
                | Some i -> i < List.assoc k pos
                | None -> not (List.mem d in_cycle))
              (IG.deps g k))
          order
      in
      no_dups && same_set && topo)

let suite =
  "depgraph"
  >::: [
         "empty" >:: test_empty;
         "set_deps" >:: test_set_deps;
         "set_deps replaces" >:: test_set_deps_replaces;
         "duplicates" >:: test_duplicates;
         "remove" >:: test_remove;
         "persistent" >:: test_persistent;
         "plan unknown key" >:: test_plan_unknown_key;
         "plan chain" >:: test_plan_chain;
         "plan diamond" >:: test_plan_diamond;
         "plan ignores unrelated" >:: test_plan_ignores_unrelated;
         "self loop" >:: test_self_loop;
         "cycle and downstream" >:: test_cycle_and_downstream;
         "cycle after ok key" >:: test_cycle_after_ok_key;
         "break cycle" >:: test_break_cycle;
         "plan many" >:: test_plan_many;
         "long chain" >:: test_long_chain;
         QCheck_ounit.to_ounit2_test prop_invariant;
         QCheck_ounit.to_ounit2_test prop_last_write_wins;
         QCheck_ounit.to_ounit2_test prop_plan;
       ]

let () = run_test_tt_main suite
