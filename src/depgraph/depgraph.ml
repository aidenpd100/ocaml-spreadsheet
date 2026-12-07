module type Key = sig
  type t

  val compare : t -> t -> int
end

module type S = sig
  type key
  type t

  val empty : t
  val set_deps : t -> key -> key list -> t
  val remove : t -> key -> t
  val deps : t -> key -> key list
  val dependents : t -> key -> key list
  val keys : t -> key list

  type plan = { order : key list; in_cycle : key list }

  val recalc_plan : t -> key -> plan
  val recalc_plan_many : t -> key list -> plan
  val edges : t -> (key * key) list
end

module Make (Key : Key) : S with type key = Key.t = struct
  type key = Key.t

  module KMap = Map.Make (Key)
  module KSet = Set.Make (Key)

  (* forward: k -> the keys k depends on.
     reverse: k -> the keys that depend on k.
     Invariant: b is in (forward a) iff a is in (reverse b).
     Keys whose set would be empty are not stored at all, so both maps only
     hold keys that actually have edges. *)
  type t = { forward : KSet.t KMap.t; reverse : KSet.t KMap.t }

  type plan = { order : key list; in_cycle : key list }

  let empty = { forward = KMap.empty; reverse = KMap.empty }

  (* The set stored at [k], or the empty set if [k] is absent. *)
  let get (m : KSet.t KMap.t) (k : key) : KSet.t =
    Option.value (KMap.find_opt k m) ~default:KSet.empty

  (* Store [s] at [k], removing the entry instead when [s] is empty. *)
  let put (m : KSet.t KMap.t) (k : key) (s : KSet.t) : KSet.t KMap.t =
    if KSet.is_empty s then KMap.remove k m else KMap.add k s m

  let set_deps g k ds =
    let old_deps = get g.forward k in
    let new_deps = KSet.of_list ds in
    (* Dependencies k no longer has: k is no longer their dependent. *)
    let reverse =
      KSet.fold
        (fun d rev -> put rev d (KSet.remove k (get rev d)))
        (KSet.diff old_deps new_deps) g.reverse
    in
    (* Dependencies k has gained: k is now their dependent. *)
    let reverse =
      KSet.fold
        (fun d rev -> put rev d (KSet.add k (get rev d)))
        (KSet.diff new_deps old_deps) reverse
    in
    { forward = put g.forward k new_deps; reverse }

  let remove g k = set_deps g k []
  let deps g k = KSet.elements (get g.forward k)
  let dependents g k = KSet.elements (get g.reverse k)

  let keys g =
    let add_keys m acc = KMap.fold (fun k _ acc -> KSet.add k acc) m acc in
    KSet.elements (add_keys g.forward (add_keys g.reverse KSet.empty))

  (* Step 1: every key reachable from [starts] along reverse edges.
     DFS with an explicit stack, so deep chains can't overflow the call stack. *)
  let affected g starts =
    let rec go visited stack =
      match stack with
      | [] -> visited
      | k :: rest ->
          if KSet.mem k visited then go visited rest
          else
            let rest = KSet.fold (fun d acc -> d :: acc) (get g.reverse k) rest in
            go (KSet.add k visited) rest
    in
    go KSet.empty starts

  (* Step 2: Kahn's alg restricted to the affected set [r]. *)
  let recalc_plan_many g starts =
    let r = affected g starts in
    (* For each affected key, how many of its dependencies are also affected
       (and so must be recomputed before it). Dependencies outside [r] are
       unchanged, so they don't count. *)
    let waiting =
      KSet.fold
        (fun k m -> KMap.add k (KSet.cardinal (KSet.inter (get g.forward k) r)) m)
        r KMap.empty
    in
    let ready =
      KMap.fold (fun k n acc -> if n = 0 then k :: acc else acc) waiting []
    in
    (* [ready] holds keys whose affected dependencies are all done. Taking
       them in any order gives a valid topological order; we use it as a
       stack. Every dependent of an affected key is itself affected (that's
       how [r] was built), so its count is always in [waiting]. *)
    let rec loop waiting order ready =
      match ready with
      | [] -> List.rev order
      | k :: rest ->
          let waiting, ready =
            KSet.fold
              (fun d (waiting, ready) ->
                let n = KMap.find d waiting - 1 in
                let ready = if n = 0 then d :: ready else ready in
                (KMap.add d n waiting, ready))
              (get g.reverse k) (waiting, rest)
          in
          loop waiting (k :: order) ready
    in
    let order = loop waiting [] ready in
    (* Anything never output was still waiting on a key in a cycle. *)
    let in_cycle = KSet.elements (KSet.diff r (KSet.of_list order)) in
    { order; in_cycle }

  let recalc_plan g k = recalc_plan_many g [ k ]

  let edges g =
    KMap.fold
      (fun k ds acc -> KSet.fold (fun d acc -> (k, d) :: acc) ds acc)
      g.forward []
    |> List.rev
end
