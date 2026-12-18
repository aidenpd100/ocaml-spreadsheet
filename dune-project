(lang dune 3.24)
(using menhir 2.1)

(name camlsheet)
(generate_opam_files true)

(authors "Nikay Jones" "Aiden Deffner" "Max Voeltner")
(maintainers "njones86@jh.edu" "adeffne2@jh.edu" "mvoeltn1@jh.edu")

(package
 (name camlsheet)
 (allow_empty)
 (synopsis "A web spreadsheet with incremental recalculation, written in OCaml")
 (description
  "An interactive web-based spreadsheet featuring formula evaluation,
   dependency tracking, incremental recalculation, undo and redo,
   JSON persistence, and a ReScript React frontend.")
 (depends
  (ocaml (>= 5.5.0))
  dune
  core
  ppx_jane
  yojson
  ppx_yojson_conv
  menhir
  dream
  lwt
  lwt_ppx
  (sexplib0 :with-test)
  (ounit2 :with-test)
  (qcheck-core :with-test)
  (qcheck-ounit :with-test)
  (bisect_ppx_ng :with-test)))